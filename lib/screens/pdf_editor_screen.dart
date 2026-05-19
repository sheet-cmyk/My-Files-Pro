import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:share_plus/share_plus.dart';
import 'package:syncfusion_flutter_pdf/pdf.dart';
import 'package:pdf/pdf.dart' as pw_format;
import 'package:pdf/widgets.dart' as pw;
import '../services/storage_service.dart';
import '../l10n/strings.dart';
import 'image_editor_screen.dart';

// ─── _ImgEntry ────────────────────────────────────────────────────────────────

class _ImgEntry {
  final File original;
  Uint8List? edited;
  _ImgEntry(this.original);
}

// ─── Merge workflow ───────────────────────────────────────────────────────────

class PdfMergeWorkflow {
  static Future<void> open(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _MergeSheet(),
    );
  }
}

class _MergeSheet extends StatefulWidget {
  const _MergeSheet();
  @override
  State<_MergeSheet> createState() => _MergeSheetState();
}

class _MergeSheetState extends State<_MergeSheet>
    with LocaleAware<_MergeSheet> {
  List<PlatformFile> _files = [];
  List<Directory> _folders = [];
  Directory? _targetFolder;
  bool _processing = false;
  bool _loadingFolders = true;
  final TextEditingController _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFolders();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFolders() async {
    final folders = await StorageService.getFolders();
    if (mounted) {
      setState(() {
        _folders = folders;
        _loadingFolders = false;
      });
    }
  }

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['pdf'],
    );
    if (result != null) {
      final existing = {for (final f in _files) f.path};
      final added = result.files.where((f) => !existing.contains(f.path));
      setState(() => _files = [..._files, ...added]);
    }
  }

  void _removeFile(int i) => setState(() => _files.removeAt(i));

  Future<void> _pickFolder() async {
    if (_folders.isEmpty) return;
    final chosen = await _showFolderPicker(
        context, _folders, _targetFolder, const Color(0xFF5C35CC));
    if (chosen != null) setState(() => _targetFolder = chosen);
  }

  Future<void> _merge() async {
    if (_files.length < 2) {
      _snack(context, S.selectAtLeast2Pdf, error: true);
      return;
    }
    if (_targetFolder == null) {
      _snack(context, S.chooseFolderFirst, error: true);
      return;
    }
    setState(() => _processing = true);
    try {
      final docs = <PdfDocument>[];
      for (final f in _files) {
        docs.add(PdfDocument(inputBytes: await File(f.path!).readAsBytes()));
      }
      final output = PdfDocument();
      for (final doc in docs) {
        for (int i = 0; i < doc.pages.count; i++) {
          final src = doc.pages[i];
          final template = src.createTemplate();
          final newPage = output.pages.add();
          newPage.graphics
              .drawPdfTemplate(template, const Offset(0, 0), src.size);
        }
      }
      final bytes = output.saveSync();
      output.dispose();
      for (final d in docs) d.dispose();

      final raw = _nameCtrl.text.trim();
      final name = raw.isEmpty
          ? StorageService.generateName('merged', 'pdf')
          : raw.toLowerCase().endsWith('.pdf') ? raw : '$raw.pdf';
      final saved =
          await StorageService.saveBytes(_targetFolder!.path, name, bytes);

      if (mounted) {
        setState(() => _processing = false);
        final fn = StorageService.basename(_targetFolder!.path);
        _showResultActions(context, saved.path, fn);
      }
    } catch (e) {
      if (mounted) {
        _snack(context, '${S.saveError}$e', error: true);
        setState(() => _processing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final folderName = _targetFolder != null
        ? StorageService.basename(_targetFolder!.path)
        : null;
    final folderDisplayName = folderName != null ? S.folderDisplayName(folderName) : null;
    final folderEmoji =
        folderName != null ? (StorageService.folderEmojis[folderName] ?? '📁') : null;

    return Stack(children: [
      Directionality(
        textDirection: S.textDir,
        child: Container(
          margin: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF5C88A),
            borderRadius: BorderRadius.circular(28),
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _sheetTitle(S.mergePdf, Icons.merge_rounded,
                  const Color(0xFF5C35CC)),
              const SizedBox(height: 16),
              if (_files.isEmpty)
                _emptyHint(S.tapSelectPdf)
              else
                ..._files.asMap().entries.map((e) => Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _fileChipRemovable(e.value.name,
                          () => _removeFile(e.key)),
                    )),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _pickFiles,
                icon: const Icon(Icons.add_rounded),
                label: Text(
                    _files.isEmpty
                        ? S.selectPdfFiles
                        : S.addMore,
                    style:
                        GoogleFonts.cairo(fontWeight: FontWeight.w700)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF5C35CC),
                  side: const BorderSide(
                      color: Color(0xFF5C35CC), width: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 14),
              Text('${S.wordEditorFileName}:',
                  style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: Colors.black54,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              TextField(
                controller: _nameCtrl,
                textDirection: S.textDir,
                style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700),
                decoration: InputDecoration(
                  hintText: S.optionalAutoName,
                  hintStyle: GoogleFonts.cairo(fontSize: 13, color: Colors.black38),
                  suffixText: '.pdf',
                  suffixStyle: GoogleFonts.cairo(color: Colors.black45, fontSize: 13),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  filled: true,
                  fillColor: Colors.white.withValues(alpha: 0.65),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(S.saveIn,
                  style: GoogleFonts.cairo(
                      fontSize: 13,
                      color: Colors.black54,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 6),
              _folderPickerRow(
                  folderDisplayName, folderEmoji, const Color(0xFF5C35CC)),
              const SizedBox(height: 14),
              ElevatedButton.icon(
                onPressed:
                    _files.length >= 2 && _targetFolder != null
                        ? _merge
                        : null,
                icon: const Icon(Icons.merge_rounded,
                    color: Colors.white),
                label: Text(
                    _files.length >= 2
                        ? S.mergePdfCount(_files.length)
                        : S.atLeast2,
                    style: GoogleFonts.cairo(
                        fontWeight: FontWeight.w800,
                        color: Colors.white)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _files.length >= 2 && _targetFolder != null
                      ? const Color(0xFF5C35CC)
                      : Colors.grey,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      if (_processing) _buildProgressOverlay(S.merging),
    ]);
  }

  Widget _folderPickerRow(
      String? name, String? emoji, Color accent) {
    final hasFolder = name != null;
    return GestureDetector(
      onTap: _loadingFolders ? null : _pickFolder,
      child: Container(
        padding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: hasFolder
              ? Colors.white.withValues(alpha: 0.65)
              : Colors.orange.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: hasFolder
                  ? accent.withValues(alpha: 0.5)
                  : Colors.orange,
              width: 1.5),
        ),
        child: _loadingFolders
            ? const Center(
                child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2)))
            : Row(children: [
                Icon(Icons.keyboard_arrow_down_rounded,
                    color: hasFolder ? accent : Colors.orange,
                    size: 22),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    name ?? S.chooseFolderRequired,
                    style: GoogleFonts.cairo(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: hasFolder
                            ? Colors.black87
                            : Colors.orange.shade800),
                  ),
                ),
                if (emoji != null)
                  Text(emoji, style: const TextStyle(fontSize: 18)),
              ]),
      ),
    );
  }
}

// ─── Image → PDF workflow ─────────────────────────────────────────────────────

class ImageToPdfWorkflow {
  static Future<void> open(BuildContext context) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _ImageToPdfSheet(),
    );
  }
}

class _ImageToPdfSheet extends StatefulWidget {
  const _ImageToPdfSheet();
  @override
  State<_ImageToPdfSheet> createState() => _ImageToPdfSheetState();
}

class _ImageToPdfSheetState extends State<_ImageToPdfSheet>
    with LocaleAware<_ImageToPdfSheet> {
  List<_ImgEntry> _images = [];
  List<Directory> _folders = [];
  Directory? _targetFolder;
  bool _processing = false;
  bool _loadingFolders = true;
  String _progressMsg = '';
  final TextEditingController _nameCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadFolders();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadFolders() async {
    final folders = await StorageService.getFolders();
    if (mounted) {
      setState(() {
        _folders = folders;
        _loadingFolders = false;
        // No default — user must explicitly choose
      });
    }
  }

  Future<void> _pickImages() async {
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'heic'],
    );
    if (result != null) {
      final existing = {for (final e in _images) e.original.path};
      final added = result.files
          .where((f) => f.path != null && !existing.contains(f.path))
          .map((f) => _ImgEntry(File(f.path!)));
      setState(() => _images = [..._images, ...added]);
    }
  }

  void _removeImage(int i) => setState(() => _images.removeAt(i));

  void _moveUp(int i) {
    if (i <= 0) return;
    setState(() {
      final tmp = _images[i - 1];
      _images[i - 1] = _images[i];
      _images[i] = tmp;
    });
  }

  void _moveDown(int i) {
    if (i >= _images.length - 1) return;
    setState(() {
      final tmp = _images[i + 1];
      _images[i + 1] = _images[i];
      _images[i] = tmp;
    });
  }

  Future<void> _editImage(int i) async {
    final entry = _images[i];
    final result = await ImageEditorScreen.push(
      context,
      entry.original,
      existing: entry.edited,
    );
    if (result != null && mounted) {
      setState(() => _images[i].edited = result);
    }
  }

  Future<void> _pickFolder() async {
    if (_folders.isEmpty) return;
    final chosen = await _showFolderPicker(
        context, _folders, _targetFolder, const Color(0xFF1565C0));
    if (chosen != null) setState(() => _targetFolder = chosen);
  }

  Future<void> _convert() async {
    if (_images.isEmpty || _targetFolder == null) return;
    setState(() {
      _processing = true;
      _progressMsg = S.converting;
    });
    try {
      final doc = pw.Document();
      for (int i = 0; i < _images.length; i++) {
        setState(() =>
            _progressMsg = S.processingImage(i + 1, _images.length));
        final bytes = _images[i].edited ??
            await _images[i].original.readAsBytes();
        final pwImg = pw.MemoryImage(bytes);
        final imgW = (pwImg.width ?? 595).toDouble();
        final imgH = (pwImg.height ?? 842).toDouble();
        const a4Long = 841.89;
        final longSide = imgW > imgH ? imgW : imgH;
        final scale = a4Long / longSide;
        final pageW = imgW * scale;
        final pageH = imgH * scale;
        doc.addPage(pw.Page(
          pageFormat: pw_format.PdfPageFormat(pageW, pageH),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(pwImg, fit: pw.BoxFit.fill),
        ));
      }
      setState(() => _progressMsg = S.savingFile);
      final pdfBytes = await doc.save();
      final raw = _nameCtrl.text.trim();
      final name = raw.isEmpty
          ? StorageService.generateName('images_to_pdf', 'pdf')
          : raw.toLowerCase().endsWith('.pdf') ? raw : '$raw.pdf';
      final saved =
          await StorageService.saveBytes(_targetFolder!.path, name, pdfBytes);

      if (mounted) {
        setState(() => _processing = false);
        final fn = StorageService.basename(_targetFolder!.path);
        _showResultActions(context, saved.path, fn);
      }
    } catch (e) {
      if (mounted) {
        _snack(context, '${S.saveError}$e', error: true);
        setState(() => _processing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(children: [
      _buildSheet(),
      if (_processing) _buildProgressOverlay(_progressMsg),
    ]);
  }

  Widget _buildSheet() {
    final folderName = _targetFolder != null
        ? StorageService.basename(_targetFolder!.path)
        : null;
    final folderDisplayName = folderName != null ? S.folderDisplayName(folderName) : null;
    final folderEmoji = folderName != null
        ? (StorageService.folderEmojis[folderName] ?? '📁')
        : null;
    const accent = Color(0xFF1565C0);
    final editedCount = _images.where((e) => e.edited != null).length;

    return Directionality(
      textDirection: S.textDir,
      child: DraggableScrollableSheet(
        initialChildSize: 0.88,
        minChildSize: 0.5,
        maxChildSize: 0.96,
        builder: (_, ctrl) => Container(
          decoration: const BoxDecoration(
            color: Color(0xFFF5C88A),
            borderRadius:
                BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: Column(children: [
            // drag handle
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 4),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(2)),
            ),
            // Header
            Padding(
              padding:
                  const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(S.imagesToPdf,
                        style: GoogleFonts.cairo(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: accent)),
                    const SizedBox(width: 10),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                          color: accent,
                          borderRadius: BorderRadius.circular(12)),
                      child: const Icon(Icons.image_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ]),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView(
                controller: ctrl,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  // ── Images area ──
                  if (_images.isEmpty)
                    GestureDetector(
                      onTap: _pickImages,
                      child: Container(
                        height: 160,
                        decoration: BoxDecoration(
                          color:
                              Colors.white.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                              color:
                                  accent.withValues(alpha: 0.4),
                              width: 2),
                        ),
                        child: Column(
                          mainAxisAlignment:
                              MainAxisAlignment.center,
                          children: [
                            Icon(
                                Icons
                                    .add_photo_alternate_rounded,
                                size: 48,
                                color:
                                    accent.withValues(alpha: 0.7)),
                            const SizedBox(height: 8),
                            Text(S.tapSelectImages,
                                style: GoogleFonts.cairo(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: accent.withValues(
                                        alpha: 0.8))),
                            Text('JPG · PNG · WEBP',
                                style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    color: Colors.black38)),
                          ],
                        ),
                      ),
                    )
                  else ...[
                    Row(
                        mainAxisAlignment:
                            MainAxisAlignment.spaceBetween,
                        children: [
                          GestureDetector(
                            onTap: () =>
                                setState(() => _images.clear()),
                            child: Text(S.clearAll,
                                style: GoogleFonts.cairo(
                                    fontSize: 12,
                                    color: Colors.red,
                                    fontWeight:
                                        FontWeight.w600)),
                          ),
                          Row(children: [
                            if (editedCount > 0)
                              Container(
                                margin:
                                    const EdgeInsets.only(left: 8),
                                padding:
                                    const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3),
                                decoration: BoxDecoration(
                                    color: Colors.green,
                                    borderRadius:
                                        BorderRadius.circular(
                                            12)),
                                child: Text(
                                    S.editedCount(editedCount),
                                    style: GoogleFonts.cairo(
                                        fontSize: 11,
                                        color: Colors.white,
                                        fontWeight:
                                            FontWeight.w700)),
                              ),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4),
                              decoration: BoxDecoration(
                                  color: accent,
                                  borderRadius:
                                      BorderRadius.circular(20)),
                              child: Text(
                                  S.imagesCount(_images.length),
                                  style: GoogleFonts.cairo(
                                      fontSize: 13,
                                      fontWeight:
                                          FontWeight.w700,
                                      color: Colors.white)),
                            ),
                          ]),
                        ]),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 145,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        reverse: true,
                        itemCount: _images.length,
                        itemBuilder: (_, i) => _ImageThumb(
                          entry: _images[i],
                          index: i,
                          total: _images.length,
                          onRemove: () => _removeImage(i),
                          onMoveUp:
                              i > 0 ? () => _moveUp(i) : null,
                          onMoveDown: i < _images.length - 1
                              ? () => _moveDown(i)
                              : null,
                          onEdit: () => _editImage(i),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 12),

                  // ── Pick images button ──
                  OutlinedButton.icon(
                    onPressed: _pickImages,
                    icon: const Icon(
                        Icons.add_photo_alternate_rounded),
                    label: Text(
                        _images.isEmpty
                            ? S.selectImages
                            : S.addMore,
                        style: GoogleFonts.cairo(
                            fontWeight: FontWeight.w700)),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: accent,
                      side:
                          BorderSide(color: accent, width: 1.5),
                      padding: const EdgeInsets.symmetric(
                          vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(16)),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── File name ──
                  Text('${S.wordEditorFileName}:',
                      style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _nameCtrl,
                    textDirection: S.textDir,
                    style: GoogleFonts.cairo(fontSize: 14, fontWeight: FontWeight.w700),
                    decoration: InputDecoration(
                      hintText: S.optionalAutoName,
                      hintStyle: GoogleFonts.cairo(fontSize: 13, color: Colors.black38),
                      suffixText: '.pdf',
                      suffixStyle: GoogleFonts.cairo(color: Colors.black45, fontSize: 13),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.65),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Folder picker ──
                  Text(S.saveIn,
                      style: GoogleFonts.cairo(
                          fontSize: 13,
                          color: Colors.black54,
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  GestureDetector(
                    onTap:
                        _loadingFolders ? null : _pickFolder,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 13),
                      decoration: BoxDecoration(
                        color: folderName != null
                            ? Colors.white
                                .withValues(alpha: 0.65)
                            : Colors.orange
                                .withValues(alpha: 0.15),
                        borderRadius:
                            BorderRadius.circular(14),
                        border: Border.all(
                            color: folderName != null
                                ? accent.withValues(alpha: 0.5)
                                : Colors.orange,
                            width: 1.5),
                      ),
                      child: _loadingFolders
                          ? const Center(
                              child: SizedBox(
                                  width: 20,
                                  height: 20,
                                  child:
                                      CircularProgressIndicator(
                                          strokeWidth: 2)))
                          : Row(children: [
                              Icon(
                                  Icons
                                      .keyboard_arrow_down_rounded,
                                  color: folderName != null
                                      ? accent
                                      : Colors.orange,
                                  size: 22),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  folderDisplayName ??
                                      S.chooseFolderRequired,
                                  style: GoogleFonts.cairo(
                                      fontWeight:
                                          FontWeight.w700,
                                      fontSize: 15,
                                      color: folderName != null
                                          ? Colors.black87
                                          : Colors
                                              .orange.shade800),
                                ),
                              ),
                              if (folderEmoji != null)
                                Text(folderEmoji,
                                    style: const TextStyle(
                                        fontSize: 18)),
                            ]),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // ── Convert button ──
                  ElevatedButton.icon(
                    onPressed: _images.isNotEmpty &&
                            _targetFolder != null
                        ? _convert
                        : null,
                    icon: const Icon(
                        Icons.picture_as_pdf_rounded,
                        color: Colors.white),
                    label: Text(
                        _targetFolder == null
                            ? S.chooseFolderFirst
                            : _images.isNotEmpty
                                ? S.convertImagesCount(_images.length)
                                : S.selectImageFirst,
                        style: GoogleFonts.cairo(
                            fontWeight: FontWeight.w800,
                            color: Colors.white)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor:
                          _images.isNotEmpty &&
                                  _targetFolder != null
                              ? accent
                              : Colors.grey,
                      padding: const EdgeInsets.symmetric(
                          vertical: 16),
                      shape: RoundedRectangleBorder(
                          borderRadius:
                              BorderRadius.circular(16)),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// ── Image thumbnail widget ────────────────────────────────────────────────────

class _ImageThumb extends StatelessWidget {
  final _ImgEntry entry;
  final int index;
  final int total;
  final VoidCallback onRemove;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final VoidCallback onEdit;

  const _ImageThumb({
    required this.entry,
    required this.index,
    required this.total,
    required this.onRemove,
    required this.onEdit,
    this.onMoveUp,
    this.onMoveDown,
  });

  @override
  Widget build(BuildContext context) {
    final isEdited = entry.edited != null;
    return Container(
      width: 110,
      margin: const EdgeInsets.only(left: 10),
      child: Stack(children: [
        // image
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: isEdited
              ? Image.memory(entry.edited!,
                  width: 110,
                  height: 145,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      _broken())
              : Image.file(entry.original,
                  width: 110,
                  height: 145,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) =>
                      _broken()),
        ),
        // edited badge
        if (isEdited)
          Positioned(
            bottom: 30,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: Colors.green.shade600,
                    borderRadius: BorderRadius.circular(8)),
                child: Text(S.edited,
                    style: GoogleFonts.cairo(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ),
        // order badge
        Positioned(
          top: 6,
          right: 6,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF1565C0),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 1.5),
            ),
            child: Center(
              child: Text('${index + 1}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800)),
            ),
          ),
        ),
        // remove button
        Positioned(
          top: 6,
          left: 6,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.red.shade600,
                shape: BoxShape.circle,
                border:
                    Border.all(color: Colors.white, width: 1.5),
              ),
              child: const Icon(Icons.close_rounded,
                  color: Colors.white, size: 13),
            ),
          ),
        ),
        // edit button
        Positioned(
          bottom: 6,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (total > 1 && onMoveUp != null)
                _arrow(Icons.arrow_back_ios_rounded, onMoveUp!),
              GestureDetector(
                onTap: onEdit,
                child: Container(
                  width: 28,
                  height: 28,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    color: isEdited
                        ? Colors.green.shade700
                        : Colors.black.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.edit_rounded,
                      color: Colors.white, size: 14),
                ),
              ),
              if (total > 1 && onMoveDown != null)
                _arrow(Icons.arrow_forward_ios_rounded, onMoveDown!),
            ],
          ),
        ),
      ]),
    );
  }

  Widget _broken() => Container(
      color: Colors.grey.shade200,
      child:
          const Icon(Icons.broken_image_rounded, color: Colors.grey));

  Widget _arrow(IconData icon, VoidCallback onTap) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 24,
          height: 24,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: Colors.black54,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Icon(icon, color: Colors.white, size: 11),
        ),
      );
}

// ─── Shared folder picker dialog ──────────────────────────────────────────────

Future<Directory?> _showFolderPicker(BuildContext context,
    List<Directory> folders, Directory? current, Color accent) async {
  return showDialog<Directory>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: S.textDir,
      child: AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        backgroundColor: const Color(0xFFF5C88A),
        title: Text(S.chooseFolderDialog,
            style: GoogleFonts.cairo(
                fontWeight: FontWeight.w800, fontSize: 18)),
        contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: folders.length,
            separatorBuilder: (_, __) => const SizedBox(height: 4),
            itemBuilder: (_, i) {
              final dir = folders[i];
              final name = StorageService.basename(dir.path);
              final emoji =
                  StorageService.folderEmojis[name] ?? '📁';
              final selected = current?.path == dir.path;
              return GestureDetector(
                onTap: () => Navigator.pop(ctx, dir),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: selected
                        ? accent
                        : Colors.white.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(children: [
                    Text(emoji,
                        style: const TextStyle(fontSize: 20)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(S.folderDisplayName(name),
                          style: GoogleFonts.cairo(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                              color: selected
                                  ? Colors.white
                                  : Colors.black87)),
                    ),
                    if (selected)
                      const Icon(Icons.check_circle_rounded,
                          color: Colors.white, size: 20),
                  ]),
                ),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(S.cancel,
                style: GoogleFonts.cairo(color: Colors.black54)),
          ),
        ],
      ),
    ),
  );
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

void _snack(BuildContext ctx, String msg, {bool error = false}) {
  ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
    content: Text(msg, style: GoogleFonts.cairo()),
    backgroundColor: error ? Colors.red : Colors.green,
    duration: const Duration(seconds: 3),
  ));
}

Future<void> _showResultActions(
    BuildContext ctx, String path, String folderName) async {
  if (!ctx.mounted) return;
  await showModalBottomSheet(
    context: ctx,
    backgroundColor: Colors.transparent,
    builder: (_) => Directionality(
      textDirection: S.textDir,
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.check_circle_rounded,
                  color: Colors.green.shade600, size: 32),
            ),
            const SizedBox(height: 12),
            Text(S.savedSuccess,
                style: GoogleFonts.cairo(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('${S.inFolderQuoted} "${S.folderDisplayName(folderName)}"',
                style: GoogleFonts.cairo(
                    fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 24),
            Row(children: [
              // Share button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(_);
                    await Share.shareXFiles(
                      [XFile(path)],
                      subject: StorageService.basename(path),
                    );
                  },
                  icon: const Icon(Icons.share_rounded,
                      color: Colors.white),
                  label: Text(S.share,
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Open button
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(_);
                    await OpenFile.open(path);
                  },
                  icon: const Icon(Icons.open_in_new_rounded,
                      color: Colors.white),
                  label: Text(S.openFile,
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5C35CC),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    ),
  );
}

Widget _buildProgressOverlay([String? msg]) {
  final label = msg ?? S.processing;
  return Container(
    color: Colors.black.withValues(alpha: 0.6),
    child: Center(
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: Color(0xFF1565C0)),
            const SizedBox(height: 16),
            Text(label,
                style: GoogleFonts.cairo(
                    fontSize: 16, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    ),
  );
}

Widget _sheetTitle(String title, IconData icon, Color color) {
  return Row(
    mainAxisAlignment: MainAxisAlignment.end,
    children: [
      Text(title,
          style: GoogleFonts.cairo(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: color)),
      const SizedBox(width: 10),
      Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    ],
  );
}

Widget _emptyHint(String hint) {
  return Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.4),
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.black26, width: 1),
    ),
    child: Center(
      child: Text(hint,
          style: GoogleFonts.cairo(color: Colors.black45, fontSize: 14)),
    ),
  );
}

Widget _fileChipRemovable(String name, VoidCallback onRemove) {
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(children: [
      GestureDetector(
        onTap: onRemove,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: Colors.red.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.close_rounded, color: Colors.red, size: 14),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(name,
            style: GoogleFonts.cairo(
                fontSize: 13, fontWeight: FontWeight.w700),
            overflow: TextOverflow.ellipsis),
      ),
      const SizedBox(width: 8),
      const Text('📄', style: TextStyle(fontSize: 20)),
    ]),
  );
}
