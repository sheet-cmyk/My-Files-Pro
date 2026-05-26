import 'dart:io';
import 'dart:convert';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:dart_quill_delta/dart_quill_delta.dart' as qd;
import 'package:xml/xml.dart' as xml_lib;
import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:open_file/open_file.dart';
import 'package:pdf/pdf.dart' as pf;
import 'package:pdf/widgets.dart' as pw;
import '../l10n/strings.dart';
import '../services/storage_service.dart';

// ── Save types ────────────────────────────────────────────────────────────────

enum _Fmt { docx, pdf }

class _SaveResult {
  final Directory folder;
  final String name;
  final _Fmt fmt;
  _SaveResult(this.folder, this.name, this.fmt);

  String get fileName {
    final ext = '.${fmt.name}';
    return name.toLowerCase().endsWith(ext) ? name : '$name$ext';
  }
}

// ── Entry point ───────────────────────────────────────────────────────────────

class WordEditorScreen extends StatefulWidget {
  final File? initialFile;
  const WordEditorScreen({super.key, this.initialFile});

  static Future<void> open(BuildContext context, {File? file}) =>
      Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => WordEditorScreen(initialFile: file),
      ));

  @override
  State<WordEditorScreen> createState() => _WordEditorScreenState();
}

// ── State ─────────────────────────────────────────────────────────────────────

class _WordEditorScreenState extends State<WordEditorScreen>
    with LocaleAware<WordEditorScreen> {
  late quill.QuillController _ctrl;
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();

  bool _loading = true;
  bool _saving = false;
  bool _showSuggestions = false;
  File? _currentFile;
  List<_Suggestion> _suggestions = [];
  int _wordCount = 0;
  int _charCount = 0;

  List<Directory> _folders = [];
  bool _loadingFolders = true;

  // Toolbar state
  String _selectedSize = '14';
  Color? _activeTextColor;
  bool _showColorPalette = false;

  static const _blue = Color(0xFF2A5EBF);

  // ── Init ───────────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _ctrl = quill.QuillController.basic();
    _currentFile = widget.initialFile;
    _init();
    _loadFolders();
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

  Future<void> _init() async {
    if (_currentFile != null) {
      await _loadDocx(_currentFile!);
    } else {
      setState(() => _loading = false);
    }
    _ctrl.document.changes.listen((_) => _refreshStats());
    _refreshStats();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _refreshStats() {
    final text = _ctrl.document.toPlainText().trim();
    setState(() {
      _wordCount = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length;
      _charCount = text.length;
    });
  }

  // ── File I/O ───────────────────────────────────────────────────────────────

  Future<void> _loadDocx(File file) async {
    try {
      final bytes = await file.readAsBytes();
      final delta = await _DocxParser.parse(bytes);
      setState(() {
        _ctrl = quill.QuillController(
          document: quill.Document.fromDelta(delta),
          selection: const TextSelection.collapsed(offset: 0),
        );
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
      _snack('تعذّر فتح الملف: $e', error: true);
    }
  }

  // Quick save: overwrite if file exists, else show save sheet
  Future<void> _save() async {
    if (_currentFile != null) {
      setState(() => _saving = true);
      try {
        final ext = p.extension(_currentFile!.path).toLowerCase();
        final bytes = ext == '.pdf'
            ? await _PdfExporter.export(_ctrl.document)
            : await _DocxWriter.write(_ctrl.document);
        await _currentFile!.writeAsBytes(bytes);
        _snack(S.wordEditorSavedOk);
      } catch (e) {
        _snack('خطأ في الحفظ: $e', error: true);
      } finally {
        setState(() => _saving = false);
      }
    } else {
      await _saveAs();
    }
  }

  // Save with format + folder + name picker
  Future<void> _saveAs({_Fmt defaultFmt = _Fmt.docx}) async {
    if (_loadingFolders) {
      _snack('جارٍ تحميل الأقسام...');
      return;
    }
    if (_folders.isEmpty) {
      _snack('لا توجد أقسام في التطبيق', error: true);
      return;
    }
    final initialName = _currentFile != null
        ? p.basenameWithoutExtension(_currentFile!.path)
        : 'مستند';

    final result = await showModalBottomSheet<_SaveResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _DocSaveSheet(
        folders: _folders,
        initialName: initialName,
        defaultFmt: defaultFmt,
      ),
    );

    if (result == null) return;
    setState(() => _saving = true);
    try {
      final filePath = p.join(result.folder.path, result.fileName);
      final file = File(filePath);
      if (result.fmt == _Fmt.pdf) {
        await file.writeAsBytes(await _PdfExporter.export(_ctrl.document));
      } else {
        await file.writeAsBytes(await _DocxWriter.write(_ctrl.document));
        _currentFile = file;
      }
      if (mounted) {
        setState(() => _saving = false);
        _showResultSheet(
            file.path, StorageService.basename(result.folder.path));
      }
    } catch (e) {
      if (mounted) {
        _snack('خطأ في الحفظ: $e', error: true);
        setState(() => _saving = false);
      }
    }
  }

  Future<void> _openFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['docx'],
    );
    if (result == null || result.files.single.path == null) return;
    final file = File(result.files.single.path!);
    setState(() {
      _loading = true;
      _currentFile = file;
    });
    await _loadDocx(file);
  }

  Future<void> _newDocument() async {
    setState(() {
      _ctrl = quill.QuillController.basic();
      _currentFile = null;
      _showSuggestions = false;
      _showColorPalette = false;
    });
    _refreshStats();
  }

  // ── Result sheet (after save) ──────────────────────────────────────────────

  Future<void> _showResultSheet(String path, String folderName) async {
    if (!mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Directionality(
        textDirection: S.textDir,
        child: Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28)),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                  color: Colors.green.shade50, shape: BoxShape.circle),
              child: Icon(Icons.check_circle_rounded,
                  color: Colors.green.shade600, size: 32),
            ),
            const SizedBox(height: 12),
            Text(S.savedSuccess,
                style: GoogleFonts.cairo(
                    fontSize: 18, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text('في قسم "$folderName"',
                style:
                    GoogleFonts.cairo(fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await Share.shareXFiles([XFile(path)],
                        subject: p.basename(path));
                  },
                  icon: const Icon(Icons.share_rounded, color: Colors.white),
                  label: Text(S.share,
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await OpenFile.open(path);
                  },
                  icon: const Icon(Icons.open_in_new_rounded,
                      color: Colors.white),
                  label: Text(S.openFile,
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700, color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5C35CC),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                ),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  // ── Image insertion ────────────────────────────────────────────────────────

  Future<void> _insertImage() async {
    final source = await _pickImageSource();
    if (source == null) return;
    final img =
        await ImagePicker().pickImage(source: source, imageQuality: 80);
    if (img == null) return;
    final bytes = await File(img.path).readAsBytes();
    final ext = p.extension(img.path).replaceFirst('.', '').toLowerCase();
    final mime = ext == 'png' ? 'png' : 'jpeg';
    final dataUrl = 'data:image/$mime;base64,${base64Encode(bytes)}';
    _ctrl.document
        .insert(_ctrl.selection.baseOffset, quill.BlockEmbed.image(dataUrl));
    setState(() {});
  }

  Future<ImageSource?> _pickImageSource() => showModalBottomSheet<ImageSource>(
        context: context,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) => SafeArea(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 8),
            ListTile(
              leading:
                  const Icon(Icons.photo_library_rounded, color: _blue),
              title: Text('من المعرض', style: GoogleFonts.cairo()),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: _blue),
              title: Text('التقط صورة', style: GoogleFonts.cairo()),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            const SizedBox(height: 8),
          ]),
        ),
      );

  // ── Smart analysis ─────────────────────────────────────────────────────────

  void _analyzeSuggestions() {
    final text = _ctrl.document.toPlainText();
    setState(() {
      _suggestions = _SmartAnalyzer.analyze(text);
      _showSuggestions = !_showSuggestions;
    });
  }

  // ── Toolbar helpers ────────────────────────────────────────────────────────

  bool _isActive(quill.Attribute attr) =>
      _ctrl.getSelectionStyle().attributes.containsKey(attr.key);

  void _toggleAttr(quill.Attribute attr) {
    if (_isActive(attr)) {
      _ctrl.formatSelection(quill.Attribute.clone(attr, null));
    } else {
      _ctrl.formatSelection(attr);
    }
    setState(() {});
  }

  void _setAlign(String? val) {
    _ctrl.formatSelection(
      val == null
          ? quill.Attribute.clone(quill.Attribute.align, null)
          : quill.Attribute.fromKeyValue('align', val),
    );
    setState(() {});
  }

  void _setTextColor(Color? color) {
    if (color == null) {
      _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.color, null));
      _activeTextColor = null;
    } else {
      final r = color.r.toInt().toRadixString(16).padLeft(2, '0');
      final g = color.g.toInt().toRadixString(16).padLeft(2, '0');
      final b = color.b.toInt().toRadixString(16).padLeft(2, '0');
      final hex = '#$r$g$b';
      _ctrl.formatSelection(quill.Attribute.fromKeyValue('color', hex));
      _activeTextColor = color;
    }
    setState(() => _showColorPalette = false);
  }

  void _clearFormatting() {
    _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.bold, null));
    _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.italic, null));
    _ctrl.formatSelection(
        quill.Attribute.clone(quill.Attribute.underline, null));
    _ctrl.formatSelection(
        quill.Attribute.clone(quill.Attribute.strikeThrough, null));
    _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.color, null));
    _activeTextColor = null;
    setState(() {});
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.cairo()),
      backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
    ));
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: _buildAppBar(),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: _blue))
            : Column(children: [
                _buildToolbar(),
                Expanded(child: _buildEditor()),
                if (_showSuggestions) _buildSuggestionsPanel(),
                _buildStatusBar(),
              ]),
      ),
    );
  }

  AppBar _buildAppBar() {
    final fileName = _currentFile != null
        ? p.basenameWithoutExtension(_currentFile!.path)
        : S.wordEditorTitle;
    return AppBar(
      backgroundColor: _blue,
      foregroundColor: Colors.white,
      elevation: 0,
      title: Text(fileName,
          style: GoogleFonts.cairo(
              fontWeight: FontWeight.w700, color: Colors.white, fontSize: 17)),
      actions: [
        IconButton(
          icon: const Icon(Icons.folder_open_rounded),
          tooltip: S.wordEditorOpen,
          onPressed: _openFile,
        ),
        if (_saving)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Center(
              child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: Colors.white, strokeWidth: 2)),
            ),
          )
        else
          IconButton(
            icon: const Icon(Icons.save_rounded),
            tooltip: S.wordEditorSave,
            onPressed: _save,
          ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: (v) async {
            switch (v) {
              case 'new':
                _newDocument();
                break;
              case 'saveAs':
                await _saveAs();
                break;
              case 'pdf':
                await _saveAs(defaultFmt: _Fmt.pdf);
                break;
              case 'share':
                if (_currentFile != null) {
                  await Share.shareXFiles([XFile(_currentFile!.path)]);
                }
                break;
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(
                value: 'new',
                child: _menuRow(Icons.note_add_rounded, S.wordEditorNew)),
            PopupMenuItem(
                value: 'saveAs',
                child:
                    _menuRow(Icons.save_as_rounded, S.wordEditorSaveAs)),
            PopupMenuItem(
                value: 'pdf',
                child: _menuRow(
                    Icons.picture_as_pdf_rounded, S.wordEditorExportPdf)),
            if (_currentFile != null)
              PopupMenuItem(
                  value: 'share',
                  child:
                      _menuRow(Icons.share_rounded, S.wordEditorShare)),
          ],
        ),
      ],
    );
  }

  Widget _menuRow(IconData icon, String label) => Row(children: [
        Icon(icon, size: 20, color: _blue),
        const SizedBox(width: 10),
        Text(label, style: GoogleFonts.cairo()),
      ]);

  // ── Toolbar ────────────────────────────────────────────────────────────────

  Widget _buildToolbar() {
    const grey = Color(0xFF555555);

    Widget tb(IconData icon, String tip, VoidCallback fn,
        {bool active = false, Color? color}) =>
        Tooltip(
          message: tip,
          child: InkWell(
            onTap: fn,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
              decoration: active
                  ? BoxDecoration(
                      color: (color ?? _blue).withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(6),
                    )
                  : null,
              child: Icon(icon,
                  size: 22, color: active ? (color ?? _blue) : grey),
            ),
          ),
        );

    Widget div() => Container(
        width: 1,
        height: 22,
        color: Colors.grey.shade300,
        margin: const EdgeInsets.symmetric(horizontal: 3));

    final attrs = _ctrl.getSelectionStyle().attributes;
    final currentAlign = attrs['align']?.value as String?;
    final hasBold = attrs.containsKey('bold');
    final hasItalic = attrs.containsKey('italic');
    final hasUnderline = attrs.containsKey('underline');
    final hasStrike = attrs.containsKey('strike');
    final headerVal = attrs['header']?.value;

    const textColors = [
      Color(0xFF000000), Color(0xFFD32F2F), Color(0xFF1565C0),
      Color(0xFF2E7D32), Color(0xFFE65100), Color(0xFF6A1B9A),
      Color(0xFF00838F), Color(0xFF795548), Color(0xFF757575),
    ];

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        border: Border(bottom: BorderSide(color: Colors.grey.shade300)),
      ),
      child: Column(children: [
        // ── Row 1: Formatting ──────────────────────────────────────────────
        SizedBox(
          height: 44,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              tb(Icons.format_bold, 'عريض',
                  () => _toggleAttr(quill.Attribute.bold),
                  active: hasBold),
              tb(Icons.format_italic, 'مائل',
                  () => _toggleAttr(quill.Attribute.italic),
                  active: hasItalic),
              tb(Icons.format_underline, 'تسطير',
                  () => _toggleAttr(quill.Attribute.underline),
                  active: hasUnderline),
              tb(Icons.format_strikethrough, 'يتوسطه خط',
                  () => _toggleAttr(quill.Attribute.strikeThrough),
                  active: hasStrike),
              div(),
              // Text color
              Tooltip(
                message: 'لون النص',
                child: InkWell(
                  onTap: () => setState(
                      () => _showColorPalette = !_showColorPalette),
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 5),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.format_color_text_rounded,
                              size: 22, color: grey),
                          Container(
                            width: 18,
                            height: 3,
                            decoration: BoxDecoration(
                              color: _activeTextColor ?? Colors.black,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ]),
                  ),
                ),
              ),
              div(),
              tb(Icons.format_align_right, 'يمين',
                  () => _setAlign('right'),
                  active: currentAlign == 'right'),
              tb(Icons.format_align_center, 'وسط',
                  () => _setAlign('center'),
                  active: currentAlign == 'center'),
              tb(Icons.format_align_left, 'يسار',
                  () => _setAlign('left'),
                  active: currentAlign == 'left'),
              div(),
              tb(Icons.format_list_bulleted, 'قائمة نقطية',
                  () => _toggleAttr(quill.Attribute.ul),
                  active: _isActive(quill.Attribute.ul)),
              tb(Icons.format_list_numbered, 'قائمة مرقّمة',
                  () => _toggleAttr(quill.Attribute.ol),
                  active: _isActive(quill.Attribute.ol)),
              div(),
              // Headings
              _HeadingBtn(label: 'H1', active: headerVal == 1,
                  onTap: () => _toggleAttr(quill.Attribute.h1)),
              _HeadingBtn(label: 'H2', active: headerVal == 2,
                  onTap: () => _toggleAttr(quill.Attribute.h2)),
              _HeadingBtn(label: 'H3', active: headerVal == 3,
                  onTap: () => _toggleAttr(quill.Attribute.h3)),
              div(),
              // Font size
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: SizedBox(
                  height: 32,
                  child: DropdownButton<String>(
                    value: _selectedSize,
                    underline: const SizedBox(),
                    style: GoogleFonts.cairo(fontSize: 13, color: grey),
                    items: [
                      '10', '11', '12', '14', '16', '18',
                      '20', '24', '28', '32', '36'
                    ]
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s,
                                  style: GoogleFonts.cairo(fontSize: 13)),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      // Map pt values to Quill size tokens
                      final Map<String, String?> sizeMap = {
                        '10': 'small', '11': 'small', '12': 'small',
                        '14': null,
                        '16': 'large', '18': 'large', '20': 'large',
                        '24': 'huge', '28': 'huge', '32': 'huge', '36': 'huge',
                      };
                      _ctrl.formatSelection(
                        quill.Attribute.fromKeyValue('size', sizeMap[v]),
                      );
                      setState(() => _selectedSize = v);
                    },
                  ),
                ),
              ),
              div(),
              tb(Icons.undo_rounded, 'تراجع', _ctrl.undo),
              tb(Icons.redo_rounded, 'إعادة', _ctrl.redo),
            ]),
          ),
        ),

        // ── Color palette (toggles on demand) ─────────────────────────────
        if (_showColorPalette)
          Container(
            height: 42,
            color: Colors.grey.shade50,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(children: [
              Text('لون النص:',
                  style: GoogleFonts.cairo(
                      fontSize: 12, color: Colors.black54)),
              const SizedBox(width: 10),
              Expanded(
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    ...textColors.map((c) => GestureDetector(
                          onTap: () => _setTextColor(c),
                          child: Container(
                            width: 24,
                            height: 24,
                            margin: const EdgeInsets.only(
                                left: 6, top: 9, bottom: 9),
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: _activeTextColor == c
                                    ? _blue
                                    : Colors.grey.shade300,
                                width: _activeTextColor == c ? 2.5 : 1,
                              ),
                            ),
                          ),
                        )),
                    GestureDetector(
                      onTap: () => _setTextColor(null),
                      child: Container(
                        width: 24,
                        height: 24,
                        margin: const EdgeInsets.only(
                            left: 10, top: 9, bottom: 9),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.grey.shade400),
                        ),
                        child: const Icon(Icons.format_clear_rounded,
                            size: 13, color: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
            ]),
          ),

        // ── Row 2: Quick actions ───────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 8),
          child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                tb(Icons.image_rounded, S.wordEditorInsertImg, _insertImage),
                tb(Icons.format_indent_increase_rounded, 'زيادة مسافة',
                    () {
                  _ctrl.formatSelection(quill.Attribute.indentL1);
                  setState(() {});
                }),
                tb(Icons.format_indent_decrease_rounded, 'تقليل مسافة',
                    () {
                  _ctrl.formatSelection(
                      quill.Attribute.clone(quill.Attribute.indent, null));
                  setState(() {});
                }),
                tb(Icons.format_clear_rounded, 'مسح التنسيق',
                    _clearFormatting),
                tb(Icons.lightbulb_rounded, S.wordEditorSuggest,
                    _analyzeSuggestions,
                    active: _showSuggestions,
                    color: Colors.amber.shade700),
              ]),
        ),
      ]),
    );
  }

  Widget _buildEditor() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: quill.QuillEditor.basic(
        controller: _ctrl,
        config: quill.QuillEditorConfig(
          padding: const EdgeInsets.symmetric(vertical: 20),
          placeholder: S.wordEditorPlaceholder,
          autoFocus: false,
          embedBuilders: [_ImageEmbedBuilder()],
        ),
      ),
    );
  }

  Widget _buildSuggestionsPanel() {
    return Container(
      height: 148,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDE7),
        border:
            Border(top: BorderSide(color: Colors.amber.shade300, width: 1.5)),
      ),
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 2),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.close_rounded, size: 18),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: () => setState(() => _showSuggestions = false),
            ),
            const Spacer(),
            Text(S.wordEditorSuggest,
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(width: 6),
            const Icon(Icons.lightbulb_rounded,
                color: Colors.amber, size: 18),
          ]),
        ),
        Expanded(
          child: _suggestions.isEmpty
              ? Center(
                  child: Text(S.wordEditorNoSuggestions,
                      style:
                          GoogleFonts.cairo(color: Colors.grey.shade600)))
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                  itemCount: _suggestions.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (_, i) => _buildSuggCard(_suggestions[i]),
                ),
        ),
      ]),
    );
  }

  Widget _buildSuggCard(_Suggestion s) {
    return Container(
      width: 200,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: s.color.withValues(alpha: 0.35), width: 1.5),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Row(mainAxisAlignment: MainAxisAlignment.end, children: [
            Text(s.title,
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w700, fontSize: 12, color: s.color)),
            const SizedBox(width: 4),
            Icon(s.icon, size: 16, color: s.color),
          ]),
          const SizedBox(height: 4),
          Text(s.body,
              style: GoogleFonts.cairo(
                  fontSize: 11, color: Colors.black54, height: 1.4),
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      color: const Color(0xFFF1F3F4),
      child: Row(children: [
        if (_currentFile != null) ...[
          const Icon(Icons.insert_drive_file_rounded,
              size: 13, color: Color(0xFF888888)),
          const SizedBox(width: 4),
          Expanded(
            child: Text(p.basename(_currentFile!.path),
                style: GoogleFonts.cairo(
                    fontSize: 11, color: const Color(0xFF888888)),
                overflow: TextOverflow.ellipsis),
          ),
        ] else
          const Spacer(),
        Text('$_wordCount ${S.wordEditorWords} • $_charCount حرف',
            style:
                GoogleFonts.cairo(fontSize: 11, color: Colors.grey.shade600)),
      ]),
    );
  }
}

// ── Heading button ────────────────────────────────────────────────────────────

class _HeadingBtn extends StatelessWidget {
  final String label;
  final bool active;
  final VoidCallback onTap;
  const _HeadingBtn(
      {required this.label, required this.active, required this.onTap});

  static const _blue = Color(0xFF2A5EBF);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: active ? _blue.withValues(alpha: 0.13) : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
              color: active ? _blue : Colors.transparent, width: 1),
        ),
        child: Text(label,
            style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: active ? _blue : const Color(0xFF555555))),
      ),
    );
  }
}

// ── Save sheet ────────────────────────────────────────────────────────────────

class _DocSaveSheet extends StatefulWidget {
  final List<Directory> folders;
  final String initialName;
  final _Fmt defaultFmt;
  const _DocSaveSheet({
    required this.folders,
    required this.initialName,
    required this.defaultFmt,
  });

  @override
  State<_DocSaveSheet> createState() => _DocSaveSheetState();
}

class _DocSaveSheetState extends State<_DocSaveSheet> {
  late TextEditingController _nameCtrl;
  Directory? _folder;
  late _Fmt _fmt;

  static const _blue = Color(0xFF2A5EBF);

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _fmt = widget.defaultFmt;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickFolder() async {
    final chosen = await showDialog<Directory>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: S.textDir,
        child: AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          backgroundColor: Colors.white,
          title: Text('اختر القسم',
              style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w800, fontSize: 18)),
          contentPadding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: widget.folders.length,
              separatorBuilder: (_, __) => const SizedBox(height: 4),
              itemBuilder: (_, i) {
                final dir = widget.folders[i];
                final name = StorageService.basename(dir.path);
                final emoji =
                    StorageService.folderEmojis[name] ?? '📁';
                final selected = _folder?.path == dir.path;
                return GestureDetector(
                  onTap: () => Navigator.pop(ctx, dir),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    decoration: BoxDecoration(
                      color: selected ? _blue : Colors.grey.shade100,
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
    if (chosen != null) setState(() => _folder = chosen);
  }

  @override
  Widget build(BuildContext context) {
    final folderName =
        _folder != null ? StorageService.basename(_folder!.path) : null;
    final folderEmoji = folderName != null
        ? (StorageService.folderEmojis[folderName] ?? '📁')
        : null;
    final canSave =
        _folder != null && _nameCtrl.text.trim().isNotEmpty;
    final fmtColor =
        _fmt == _Fmt.pdf ? Colors.red.shade700 : _blue;

    return Directionality(
      textDirection: S.textDir,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 28,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: 16),

            // Header
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              Text('حفظ المستند',
                  style: GoogleFonts.cairo(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(width: 10),
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                    color: _blue,
                    borderRadius: BorderRadius.circular(12)),
                child:
                    const Icon(Icons.save_rounded, color: Colors.white, size: 22),
              ),
            ]),
            const SizedBox(height: 20),

            // ── Format selector ──────────────────────────────────────────
            Text('الصيغة:',
                style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                  child: _FmtTile(
                fmt: _Fmt.docx,
                label: 'Word',
                ext: 'docx',
                icon: Icons.description_rounded,
                color: _blue,
                selected: _fmt == _Fmt.docx,
                onTap: () => setState(() => _fmt = _Fmt.docx),
              )),
              const SizedBox(width: 12),
              Expanded(
                  child: _FmtTile(
                fmt: _Fmt.pdf,
                label: 'PDF',
                ext: 'pdf',
                icon: Icons.picture_as_pdf_rounded,
                color: Colors.red.shade700,
                selected: _fmt == _Fmt.pdf,
                onTap: () => setState(() => _fmt = _Fmt.pdf),
              )),
            ]),
            const SizedBox(height: 18),

            // ── Filename ─────────────────────────────────────────────────
            Text('اسم الملف:',
                style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            TextField(
              controller: _nameCtrl,
              textDirection: S.textDir,
              onChanged: (_) => setState(() {}),
              style: GoogleFonts.cairo(
                  fontSize: 14, fontWeight: FontWeight.w700),
              decoration: InputDecoration(
                suffixText: '.${_fmt.name}',
                suffixStyle:
                    GoogleFonts.cairo(color: Colors.black45, fontSize: 13),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 12),
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: _blue, width: 1.5),
                ),
              ),
            ),
            const SizedBox(height: 18),

            // ── Folder picker ─────────────────────────────────────────────
            Text('الحفظ في:',
                style: GoogleFonts.cairo(
                    fontSize: 13,
                    color: Colors.black54,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            GestureDetector(
              onTap: _pickFolder,
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 13),
                decoration: BoxDecoration(
                  color: _folder != null
                      ? Colors.grey.shade50
                      : Colors.orange.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _folder != null
                        ? _blue.withValues(alpha: 0.4)
                        : Colors.orange,
                    width: 1.5,
                  ),
                ),
                child: Row(children: [
                  Icon(Icons.keyboard_arrow_down_rounded,
                      color:
                          _folder != null ? _blue : Colors.orange, size: 22),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      folderName != null
                          ? S.folderDisplayName(folderName)
                          : 'اختر قسماً (مطلوب)',
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: folderName != null
                              ? Colors.black87
                              : Colors.orange.shade800),
                    ),
                  ),
                  if (folderEmoji != null)
                    Text(folderEmoji,
                        style: const TextStyle(fontSize: 18)),
                ]),
              ),
            ),
            const SizedBox(height: 22),

            // ── Save button ───────────────────────────────────────────────
            ElevatedButton.icon(
              onPressed: canSave
                  ? () {
                      Navigator.pop(
                          context,
                          _SaveResult(
                              _folder!, _nameCtrl.text.trim(), _fmt));
                    }
                  : null,
              icon: const Icon(Icons.save_rounded, color: Colors.white),
              label: Text(
                !canSave
                    ? (_folder == null ? 'اختر قسماً أولاً' : 'أدخل اسم الملف')
                    : 'حفظ كـ ${_fmt == _Fmt.docx ? "Word" : "PDF"}',
                style: GoogleFonts.cairo(
                    fontWeight: FontWeight.w800, color: Colors.white),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: canSave ? fmtColor : Colors.grey,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FmtTile extends StatelessWidget {
  final _Fmt fmt;
  final String label;
  final String ext;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  const _FmtTile({
    required this.fmt,
    required this.label,
    required this.ext,
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected
              ? color.withValues(alpha: 0.1)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? color : Colors.grey.shade300,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: selected ? color : Colors.grey, size: 30),
          const SizedBox(height: 5),
          Text('$label (.$ext)',
              style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: selected ? color : Colors.grey.shade600)),
        ]),
      ),
    );
  }
}

// ── DOCX Parser ───────────────────────────────────────────────────────────────

class _DocxParser {
  static Future<qd.Delta> parse(Uint8List bytes) async {
    final archive = ZipDecoder().decodeBytes(bytes);
    final docEntry = archive.findFile('word/document.xml');
    if (docEntry == null) throw Exception('ملف DOCX غير صالح');

    final xmlStr = utf8.decode(docEntry.content as List<int>);
    final doc = xml_lib.XmlDocument.parse(xmlStr);

    final delta = qd.Delta();
    final body = doc.findAllElements('w:body').firstOrNull;
    if (body == null) {
      delta.insert('\n');
      return delta;
    }

    for (final node in body.childElements) {
      if (node.localName == 'p') {
        _parseParagraph(node, delta);
      }
    }

    if (delta.isEmpty) delta.insert('\n');
    return delta;
  }

  static void _parseParagraph(xml_lib.XmlElement para, qd.Delta delta) {
    final pPr = para.findElements('w:pPr').firstOrNull;
    String? align;
    int? headingLevel;

    if (pPr != null) {
      final jc = pPr.findElements('w:jc').firstOrNull;
      align = jc?.getAttribute('w:val');
      final pStyle = pPr.findElements('w:pStyle').firstOrNull;
      final styleVal = pStyle?.getAttribute('w:val') ?? '';
      if (styleVal.toLowerCase().contains('heading')) {
        headingLevel = int.tryParse(styleVal.replaceAll(RegExp(r'\D'), ''));
      }
    }

    for (final child in para.childElements) {
      if (child.localName == 'r') {
        final rPr = child.findElements('w:rPr').firstOrNull;
        final attrs = <String, dynamic>{};

        if (rPr != null) {
          if (rPr.findElements('w:b').isNotEmpty) attrs['bold'] = true;
          if (rPr.findElements('w:i').isNotEmpty) attrs['italic'] = true;
          if (rPr.findElements('w:u').isNotEmpty) attrs['underline'] = true;
          if (rPr.findElements('w:strike').isNotEmpty) {
            attrs['strike'] = true;
          }
          final colorEl = rPr.findElements('w:color').firstOrNull;
          final colorVal = colorEl?.getAttribute('w:val');
          if (colorVal != null && colorVal != 'auto') {
            attrs['color'] = '#$colorVal';
          }
        }

        for (final t in child.findElements('w:t')) {
          final text = t.innerText;
          if (text.isNotEmpty) {
            delta.insert(text, attrs.isEmpty ? null : attrs);
          }
        }
      }
    }

    final paraAttrs = <String, dynamic>{};
    if (align == 'center') paraAttrs['align'] = 'center';
    if (align == 'right') paraAttrs['align'] = 'right';
    if (align == 'left') paraAttrs['align'] = 'left';
    if (headingLevel != null) paraAttrs['header'] = headingLevel;

    delta.insert('\n', paraAttrs.isEmpty ? null : paraAttrs);
  }
}

// ── DOCX Writer ───────────────────────────────────────────────────────────────

class _DocxWriter {
  static Future<Uint8List> write(quill.Document doc) async {
    final delta = doc.toDelta();
    final paras = _deltaToParagraphs(delta);
    final docXml = _buildDocXml(paras);
    return _buildZip(docXml);
  }

  static List<_Para> _deltaToParagraphs(qd.Delta delta) {
    final paras = <_Para>[];
    var current = _Para();

    for (final op in delta.toList()) {
      if (op.data is! String) continue;
      final text = op.data as String;
      final attrs = op.attributes ?? {};
      final chunks = text.split('\n');

      for (int i = 0; i < chunks.length; i++) {
        if (chunks[i].isNotEmpty) {
          current.runs.add(_Run(
            text: chunks[i],
            bold: attrs['bold'] == true,
            italic: attrs['italic'] == true,
            underline: attrs['underline'] == true,
            strikethrough: attrs['strike'] == true,
            size: attrs['size'] as String?,
            color: attrs['color'] as String?,
          ));
        }
        if (i < chunks.length - 1) {
          current.align = attrs['align'] as String?;
          current.heading = attrs['header'] as int?;
          paras.add(current);
          current = _Para();
        }
      }
    }
    if (current.runs.isNotEmpty) paras.add(current);
    return paras;
  }

  static String _buildDocXml(List<_Para> paras) {
    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<w:document '
          'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
          '<w:body>');

    for (final para in paras) {
      sb.write('<w:p>');

      // Paragraph properties
      final hasPPr =
          para.align != null || para.heading != null || para.runs.isEmpty;
      if (hasPPr) {
        sb.write('<w:pPr>');
        if (para.heading != null) {
          sb.write('<w:pStyle w:val="Heading${para.heading}"/>');
        }
        // RTL paragraph
        sb.write('<w:bidi/>');
        if (para.align == 'center') sb.write('<w:jc w:val="center"/>');
        if (para.align == 'right') sb.write('<w:jc w:val="right"/>');
        if (para.align == 'left') sb.write('<w:jc w:val="left"/>');
        // Paragraph spacing
        sb.write('<w:spacing w:after="120" w:line="276" w:lineRule="auto"/>');
        sb.write('</w:pPr>');
      }

      for (final run in para.runs) {
        sb.write('<w:r>');
        final hasProps = run.bold ||
            run.italic ||
            run.underline ||
            run.strikethrough ||
            run.size != null ||
            run.color != null;

        if (hasProps) {
          sb.write('<w:rPr>');
          if (run.bold) sb.write('<w:b/><w:bCs/>');
          if (run.italic) sb.write('<w:i/><w:iCs/>');
          if (run.underline) sb.write('<w:u w:val="single"/>');
          if (run.strikethrough) sb.write('<w:strike/>');
          if (run.size != null) {
            final n = run.size!;
            // Map Quill size tokens to half-points
            final hp = n == 'small'
                ? 20
                : n == 'large'
                    ? 32
                    : n == 'huge'
                        ? 48
                        : (int.tryParse(n.replaceAll('pt', '')) ?? 12) * 2;
            sb.write('<w:sz w:val="$hp"/><w:szCs w:val="$hp"/>');
          }
          if (run.color != null) {
            sb.write(
                '<w:color w:val="${run.color!.replaceFirst('#', '')}"/>');
          }
          sb.write('</w:rPr>');
        }

        final esc = run.text
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;');
        final needsSpace = esc.startsWith(' ') || esc.endsWith(' ');
        sb.write(
            '<w:t${needsSpace ? ' xml:space="preserve"' : ''}>$esc</w:t>');
        sb.write('</w:r>');
      }

      sb.write('</w:p>');
    }

    sb.write('<w:sectPr>'
        '<w:pgSz w:w="12240" w:h="15840"/>'
        '<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>'
        '<w:bidi/>'
        '</w:sectPr>'
        '</w:body></w:document>');
    return sb.toString();
  }

  static Uint8List _buildZip(String docXml) {
    final archive = Archive();

    void add(String name, String content) {
      final bytes = utf8.encode(content);
      archive.addFile(ArchiveFile(name, bytes.length, bytes));
    }

    add('[Content_Types].xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml"
    ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
  <Override PartName="/word/styles.xml"
    ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.styles+xml"/>
  <Override PartName="/word/settings.xml"
    ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.settings+xml"/>
</Types>''');

    add('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1"
    Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument"
    Target="word/document.xml"/>
</Relationships>''');

    add('word/_rels/document.xml.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1"
    Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles"
    Target="styles.xml"/>
  <Relationship Id="rId2"
    Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/settings"
    Target="settings.xml"/>
</Relationships>''');

    add('word/document.xml', docXml);

    // Styles with proper Arabic heading styles
    add('word/styles.xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:styles xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:docDefaults>
    <w:rPrDefault>
      <w:rPr>
        <w:sz w:val="28"/><w:szCs w:val="28"/>
        <w:lang w:val="ar-SA" w:bidi="ar-SA"/>
      </w:rPr>
    </w:rPrDefault>
    <w:pPrDefault>
      <w:pPr>
        <w:bidi/>
        <w:jc w:val="right"/>
        <w:spacing w:after="120"/>
      </w:pPr>
    </w:pPrDefault>
  </w:docDefaults>
  <w:style w:type="paragraph" w:default="1" w:styleId="Normal">
    <w:name w:val="Normal"/>
    <w:pPr><w:bidi/><w:jc w:val="right"/></w:pPr>
    <w:rPr><w:sz w:val="28"/><w:szCs w:val="28"/></w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading1">
    <w:name w:val="heading 1"/>
    <w:basedOn w:val="Normal"/>
    <w:pPr>
      <w:bidi/><w:jc w:val="right"/>
      <w:spacing w:before="240" w:after="120"/>
    </w:pPr>
    <w:rPr>
      <w:b/><w:bCs/>
      <w:sz w:val="52"/><w:szCs w:val="52"/>
      <w:color w:val="1F3864"/>
    </w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading2">
    <w:name w:val="heading 2"/>
    <w:basedOn w:val="Normal"/>
    <w:pPr>
      <w:bidi/><w:jc w:val="right"/>
      <w:spacing w:before="200" w:after="80"/>
    </w:pPr>
    <w:rPr>
      <w:b/><w:bCs/>
      <w:sz w:val="40"/><w:szCs w:val="40"/>
      <w:color w:val="2E4057"/>
    </w:rPr>
  </w:style>
  <w:style w:type="paragraph" w:styleId="Heading3">
    <w:name w:val="heading 3"/>
    <w:basedOn w:val="Normal"/>
    <w:pPr>
      <w:bidi/><w:jc w:val="right"/>
      <w:spacing w:before="160" w:after="60"/>
    </w:pPr>
    <w:rPr>
      <w:b/><w:bCs/>
      <w:sz w:val="32"/><w:szCs w:val="32"/>
      <w:color w:val="3D5A80"/>
    </w:rPr>
  </w:style>
</w:styles>''');

    // Settings with RTL as document default
    add('word/settings.xml', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:settings xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:bidi/>
  <w:defaultTabStop w:val="720"/>
  <w:characterSpacingControl w:val="doNotCompress"/>
</w:settings>''');

    return Uint8List.fromList(ZipEncoder().encode(archive)!);
  }
}

// ── PDF Exporter ──────────────────────────────────────────────────────────────

class _PdfExporter {
  static Future<Uint8List> export(quill.Document doc) async {
    final pdf = pw.Document();
    final delta = doc.toDelta();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: pf.PdfPageFormat.a4,
        margin: const pw.EdgeInsets.symmetric(horizontal: 48, vertical: 52),
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => _buildContent(delta),
      ),
    );

    return pdf.save();
  }

  static List<pw.Widget> _buildContent(qd.Delta delta) {
    final widgets = <pw.Widget>[];
    var spans = <pw.TextSpan>[];

    void flushPara(Map<dynamic, dynamic> paraAttrs) {
      final isH1 = paraAttrs['header'] == 1;
      final isH2 = paraAttrs['header'] == 2;
      final isH3 = paraAttrs['header'] == 3;
      final isHeading = isH1 || isH2 || isH3;
      final align = paraAttrs['align'] as String?;

      if (spans.isEmpty) {
        widgets.add(pw.SizedBox(height: isHeading ? 8 : 4));
        return;
      }

      final textAlign = align == 'center'
          ? pw.TextAlign.center
          : align == 'left'
              ? pw.TextAlign.left
              : pw.TextAlign.right;

      final fontSize = isH1
          ? 22.0
          : isH2
              ? 18.0
              : isH3
                  ? 15.0
                  : 12.0;

      widgets.add(pw.RichText(
        textDirection: pw.TextDirection.rtl,
        textAlign: textAlign,
        text: pw.TextSpan(
          children: spans,
          style: pw.TextStyle(
              fontSize: fontSize,
              fontWeight: isHeading ? pw.FontWeight.bold : null),
        ),
      ));
      widgets.add(pw.SizedBox(height: isHeading ? 10 : 5));
      spans = [];
    }

    for (final op in delta.toList()) {
      if (op.data is! String) continue;
      final text = op.data as String;
      final attrs = op.attributes ?? {};
      final lines = text.split('\n');

      for (int i = 0; i < lines.length; i++) {
        if (lines[i].isNotEmpty) {
          final decorations = <pw.TextDecoration>[];
          if (attrs['underline'] == true) {
            decorations.add(pw.TextDecoration.underline);
          }
          if (attrs['strike'] == true) {
            decorations.add(pw.TextDecoration.lineThrough);
          }

          spans.add(pw.TextSpan(
            text: lines[i],
            style: pw.TextStyle(
              fontWeight: attrs['bold'] == true ? pw.FontWeight.bold : null,
              fontStyle:
                  attrs['italic'] == true ? pw.FontStyle.italic : null,
              decoration: decorations.isEmpty
                  ? null
                  : pw.TextDecoration.combine(decorations),
            ),
          ));
        }
        if (i < lines.length - 1) {
          flushPara(attrs);
        }
      }
    }

    if (spans.isNotEmpty) flushPara({});
    return widgets.isEmpty ? [pw.Text('')] : widgets;
  }
}

// ── Smart Analyzer ────────────────────────────────────────────────────────────

class _SmartAnalyzer {
  static List<_Suggestion> analyze(String text) {
    final suggestions = <_Suggestion>[];
    final words = text.trim().isEmpty
        ? <String>[]
        : text.trim().split(RegExp(r'\s+'));
    final sentences = text
        .split(RegExp(r'[.!?،؛]+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();

    final readMins = (words.length / 200).ceil();
    suggestions.add(_Suggestion(
      icon: Icons.bar_chart_rounded,
      title: 'إحصائيات',
      body: '${words.length} كلمة • ${sentences.length} جملة\nالقراءة: ~$readMins دقيقة',
      color: const Color(0xFF2196F3),
    ));

    final longSents =
        sentences.where((s) => s.trim().split(' ').length > 30).length;
    if (longSents > 0) {
      suggestions.add(_Suggestion(
        icon: Icons.warning_amber_rounded,
        title: 'جمل طويلة',
        body: '$longSents جملة طويلة جداً.\nقسّمها لتحسين الوضوح.',
        color: Colors.orange,
      ));
    }

    if (words.length < 50 && words.isNotEmpty) {
      suggestions.add(_Suggestion(
        icon: Icons.edit_rounded,
        title: 'محتوى قصير',
        body: 'النص قصير. أضف تفاصيل أكثر\nلإثراء المحتوى.',
        color: Colors.purple,
      ));
    }

    final freq = <String, int>{};
    for (final w in words) {
      final clean = w.replaceAll(RegExp(r'[^\w؀-ۿ]'), '');
      if (clean.length > 3) freq[clean] = (freq[clean] ?? 0) + 1;
    }
    final repeated = freq.entries
        .where((e) => e.value > 3)
        .map((e) => e.key)
        .take(3)
        .toList();
    if (repeated.isNotEmpty) {
      suggestions.add(_Suggestion(
        icon: Icons.repeat_rounded,
        title: 'تكرار زائد',
        body: '${repeated.join('، ')}\nنوِّع في الألفاظ.',
        color: Colors.red.shade400,
      ));
    }

    if (words.length > 200) {
      suggestions.add(_Suggestion(
        icon: Icons.format_list_bulleted_rounded,
        title: 'نصيحة تنسيق',
        body: 'النص طويل. استخدم العناوين\nوالقوائم لتسهيل القراءة.',
        color: const Color(0xFF009688),
      ));
    }

    if (words.length >= 100 && longSents == 0 && repeated.isEmpty) {
      suggestions.add(_Suggestion(
        icon: Icons.thumb_up_rounded,
        title: 'رائع!',
        body: 'النص واضح ومنظّم جيداً.\nاستمر في الكتابة الممتازة!',
        color: Colors.green,
      ));
    }

    return suggestions;
  }
}

// ── Data models ───────────────────────────────────────────────────────────────

class _Suggestion {
  final IconData icon;
  final String title;
  final String body;
  final Color color;
  const _Suggestion(
      {required this.icon,
      required this.title,
      required this.body,
      required this.color});
}

class _Para {
  final List<_Run> runs = [];
  String? align;
  int? heading;
}

class _Run {
  final String text;
  final bool bold;
  final bool italic;
  final bool underline;
  final bool strikethrough;
  final String? size;
  final String? color;
  const _Run({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
    this.strikethrough = false,
    this.size,
    this.color,
  });
}

// ── Image Embed Builder ───────────────────────────────────────────────────────

class _ImageEmbedBuilder extends quill.EmbedBuilder {
  @override
  String get key => quill.BlockEmbed.imageType;

  @override
  bool get expanded => false;

  @override
  Widget build(
      BuildContext context, quill.EmbedContext embedContext) {
    final data = embedContext.node.value.data as String? ?? '';
    try {
      if (data.startsWith('data:')) {
        final bytes = base64Decode(data.split(',').last);
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: Image.memory(bytes, fit: BoxFit.contain),
          ),
        );
      }
      if (data.isNotEmpty) {
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 300),
            child: Image.file(File(data), fit: BoxFit.contain),
          ),
        );
      }
    } catch (_) {}
    return const Icon(Icons.broken_image_rounded,
        size: 48, color: Colors.grey);
  }
}
