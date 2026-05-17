import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../services/storage_service.dart';
import 'camera_screen.dart';

class FolderDetailScreen extends StatefulWidget {
  final String folderPath;
  final String folderName;

  const FolderDetailScreen({
    super.key,
    required this.folderPath,
    required this.folderName,
  });

  @override
  State<FolderDetailScreen> createState() => _FolderDetailScreenState();
}

class _FolderDetailScreenState extends State<FolderDetailScreen> {
  List<File> _files = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    final files = await StorageService.getFilesInDir(widget.folderPath);
    if (mounted) {
      setState(() {
        _files = files;
        _isLoading = false;
      });
    }
  }

  Future<void> _importFile() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: [
        'pdf', 'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx',
        'txt', 'zip', 'rar', '7z', 'jpg', 'jpeg', 'png', 'webp'
      ],
    );
    if (result == null) return;
    for (final pf in result.files) {
      if (pf.path != null) {
        await StorageService.copyFile(pf.path!, widget.folderPath);
      }
    }
    _load();
  }

  Future<void> _deleteFile(File file) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('حذف الملف',
              style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w800, color: Colors.red)),
          content: Text(
            'هل تريد حذف "${StorageService.basename(file.path)}"؟',
            style: GoogleFonts.cairo(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: Text('إلغاء', style: GoogleFonts.cairo()),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))),
              child: Text('حذف',
                  style: GoogleFonts.cairo(
                      fontWeight: FontWeight.w700, color: Colors.white)),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await StorageService.deleteFile(file.path);
      _load();
    }
  }

  Future<void> _openFile(File file) async {
    final result = await OpenFile.open(file.path);
    if (mounted && result.type != ResultType.done) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('لا يوجد تطبيق لفتح هذا الملف',
              style: GoogleFonts.cairo()),
          backgroundColor: Colors.orange,
        ),
      );
    }
  }

  void _showAddOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF5C88A),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 10),
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(2)),
              ),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text('إضافة ملف',
                    style: GoogleFonts.cairo(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.black87)),
              ),
              const SizedBox(height: 8),
              _OptionTile(
                icon: Icons.folder_open_rounded,
                label: 'استيراد ملف من الهاتف',
                subtitle: 'PDF، Word، صور، ZIP...',
                color: const Color(0xFF4A90D9),
                onTap: () {
                  Navigator.pop(ctx);
                  _importFile();
                },
              ),
              _OptionTile(
                icon: Icons.camera_alt_rounded,
                label: 'تصوير وحفظ هنا',
                subtitle: 'التقط صورة وأحفظها في الحافظة',
                color: const Color(0xFF7B4FDB),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      fullscreenDialog: true,
                      builder: (_) => const CameraScreen(),
                    ),
                  ).then((_) => _load());
                },
              ),
              _OptionTile(
                icon: Icons.document_scanner_rounded,
                label: 'سكن مستند PDF',
                subtitle: 'صوّر وثيقة واحفظها كـ PDF',
                color: const Color(0xFFE53935),
                onTap: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      fullscreenDialog: true,
                      builder: (_) => const CameraScreen(),
                    ),
                  ).then((_) => _load());
                },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        body: SafeArea(
          child: Column(
            children: [
              _buildHeader(),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(
                            color: Color(0xFFE8904A)))
                    : _files.isEmpty
                        ? _buildEmpty()
                        : RefreshIndicator(
                            onRefresh: _load,
                            color: const Color(0xFFE8904A),
                            child: ListView.builder(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16),
                              itemCount: _files.length,
                              itemBuilder: (ctx, i) => _FileItem(
                                file: _files[i],
                                onTap: () => _openFile(_files[i]),
                                onDelete: () => _deleteFile(_files[i]),
                              ),
                            ),
                          ),
              ),
              _buildAddButton(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    final emoji =
        StorageService.folderEmojis[widget.folderName] ?? '📁';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.arrow_forward_ios_rounded,
                  color: Colors.black87, size: 20),
            ),
          ),
          const Spacer(),
          Text(
            '$emoji  ${widget.folderName}',
            style: GoogleFonts.cairo(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: Colors.black87),
          ),
          const Spacer(),
          const SizedBox(width: 42),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('📂', style: TextStyle(fontSize: 72)),
          const SizedBox(height: 16),
          Text('الحافظة فارغة',
              style: GoogleFonts.cairo(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: Colors.black54)),
          const SizedBox(height: 8),
          Text('اضغط + لإضافة ملفات',
              style:
                  GoogleFonts.cairo(fontSize: 14, color: Colors.black38)),
        ],
      ),
    );
  }

  Widget _buildAddButton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      child: ElevatedButton.icon(
        onPressed: _showAddOptions,
        icon: const Icon(Icons.add_rounded, color: Colors.white, size: 22),
        label: Text('إضافة ملف',
            style: GoogleFonts.cairo(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Colors.white)),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFE8904A),
          minimumSize: const Size(double.infinity, 55),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          elevation: 6,
          shadowColor: const Color(0xFFE8904A).withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

class _FileItem extends StatelessWidget {
  final File file;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  const _FileItem(
      {required this.file,
      required this.onTap,
      required this.onDelete});

  @override
  Widget build(BuildContext context) {
    final name = StorageService.basename(file.path);
    final icon = StorageService.fileIcon(file.path);
    final stat = file.statSync();
    final size = StorageService.formatSize(stat.size);
    final date = DateFormat('yyyy/MM/dd  HH:mm').format(stat.modified);
    final isImage = ['jpg', 'jpeg', 'png', 'webp', 'heic']
        .contains(StorageService.extOf(file.path));

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF0A86B).withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: Colors.white.withValues(alpha: 0.5), width: 1.5),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        onTap: onTap,
        leading: isImage
            ? ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(file,
                    width: 48, height: 48, fit: BoxFit.cover),
              )
            : Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10)),
                child: Center(
                    child: Text(icon,
                        style: const TextStyle(fontSize: 26)))),
        title: Text(
          name,
          style: GoogleFonts.cairo(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: Colors.black87),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          textDirection: TextDirection.rtl,
        ),
        subtitle: Text(
          '$size  •  $date',
          style: GoogleFonts.cairo(fontSize: 10.5, color: Colors.black54),
          textDirection: TextDirection.rtl,
        ),
        trailing: IconButton(
          icon: const Icon(Icons.delete_outline_rounded,
              color: Colors.red, size: 22),
          onPressed: onDelete,
        ),
      ),
    );
  }
}

class _OptionTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _OptionTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      leading: Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
            color: color, borderRadius: BorderRadius.circular(14)),
        child: Icon(icon, color: Colors.white, size: 24),
      ),
      title: Text(label,
          style: GoogleFonts.cairo(
              fontSize: 15, fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle,
          style: GoogleFonts.cairo(fontSize: 12, color: Colors.black54)),
      onTap: onTap,
    );
  }
}
