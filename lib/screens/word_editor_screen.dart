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
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:image_picker/image_picker.dart';
import 'package:pdf/pdf.dart' as pf;
import 'package:pdf/widgets.dart' as pw;
import '../l10n/strings.dart';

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

class _WordEditorScreenState extends State<WordEditorScreen> with LocaleAware<WordEditorScreen> {
  late quill.QuillController _ctrl;
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();

  bool _loading = true;
  bool _saving = false;
  bool _showSuggestions = false;
  File? _currentFile;
  List<_Suggestion> _suggestions = [];
  int _wordCount = 0;

  @override
  void initState() {
    super.initState();
    _ctrl = quill.QuillController.basic();
    _currentFile = widget.initialFile;
    _init();
  }

  Future<void> _init() async {
    if (_currentFile != null) {
      await _loadDocx(_currentFile!);
    } else {
      setState(() => _loading = false);
    }
    _ctrl.document.changes.listen((_) => _refreshWordCount());
    _refreshWordCount();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _refreshWordCount() {
    final text = _ctrl.document.toPlainText().trim();
    setState(() => _wordCount = text.isEmpty ? 0 : text.split(RegExp(r'\s+')).length);
  }

  // ── File I/O ────────────────────────────────────────────────────────────────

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

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final bytes = await _DocxWriter.write(_ctrl.document);
      File? file = _currentFile;
      if (file == null) {
        file = await _promptSavePath();
        if (file == null) { setState(() => _saving = false); return; }
        _currentFile = file;
      }
      await file.writeAsBytes(bytes);
      _snack(S.wordEditorSavedOk);
    } catch (e) {
      _snack('خطأ في الحفظ: $e', error: true);
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<void> _saveAs() async {
    final file = await _promptSavePath();
    if (file == null) return;
    setState(() { _saving = true; _currentFile = file; });
    try {
      final bytes = await _DocxWriter.write(_ctrl.document);
      await file.writeAsBytes(bytes);
      _snack(S.wordEditorSavedOk);
    } catch (e) {
      _snack('خطأ في الحفظ: $e', error: true);
    } finally {
      setState(() => _saving = false);
    }
  }

  Future<File?> _promptSavePath() async {
    String? name;
    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController(
          text: _currentFile != null
              ? p.basenameWithoutExtension(_currentFile!.path)
              : 'مستند',
        );
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text(S.wordEditorFileName, style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
          content: TextField(
            controller: ctrl,
            autofocus: true,
            style: GoogleFonts.cairo(),
            decoration: InputDecoration(
              suffixText: '.docx',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(S.cancel, style: GoogleFonts.cairo())),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFF2A5EBF)),
              onPressed: () { name = ctrl.text.trim(); Navigator.pop(ctx); },
              child: Text(S.wordEditorSave, style: GoogleFonts.cairo()),
            ),
          ],
        );
      },
    );
    if (name == null || name!.isEmpty) return null;
    final dir = await getApplicationDocumentsDirectory();
    final docsDir = Directory(p.join(dir.path, 'WordDocs'));
    await docsDir.create(recursive: true);
    return File(p.join(docsDir.path, '$name.docx'));
  }

  Future<void> _openFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['docx'],
    );
    if (result == null || result.files.single.path == null) return;
    final file = File(result.files.single.path!);
    setState(() { _loading = true; _currentFile = file; });
    await _loadDocx(file);
  }

  Future<void> _newDocument() async {
    setState(() {
      _ctrl = quill.QuillController.basic();
      _currentFile = null;
      _showSuggestions = false;
    });
    _refreshWordCount();
  }

  // ── Image insertion ─────────────────────────────────────────────────────────

  Future<void> _insertImage() async {
    final source = await _pickImageSource();
    if (source == null) return;
    final picker = ImagePicker();
    final img = await picker.pickImage(source: source, imageQuality: 80);
    if (img == null) return;
    final bytes = await File(img.path).readAsBytes();
    final ext = p.extension(img.path).replaceFirst('.', '').toLowerCase();
    final mime = ext == 'png' ? 'png' : 'jpeg';
    final dataUrl = 'data:image/$mime;base64,${base64Encode(bytes)}';
    final index = _ctrl.selection.baseOffset;
    _ctrl.document.insert(index, quill.BlockEmbed.image(dataUrl));
    setState(() {});
  }

  Future<ImageSource?> _pickImageSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 8),
          ListTile(
            leading: const Icon(Icons.photo_library_rounded, color: Color(0xFF2A5EBF)),
            title: Text('من المعرض', style: GoogleFonts.cairo()),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
          ListTile(
            leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFF2A5EBF)),
            title: Text('التقط صورة', style: GoogleFonts.cairo()),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  // ── Smart analysis ──────────────────────────────────────────────────────────

  void _analyzeSuggestions() {
    final text = _ctrl.document.toPlainText();
    setState(() {
      _suggestions = _SmartAnalyzer.analyze(text);
      _showSuggestions = true;
    });
  }

  // ── Export ──────────────────────────────────────────────────────────────────

  Future<void> _exportPdf() async {
    setState(() => _saving = true);
    try {
      final pdfBytes = await _PdfExporter.export(_ctrl.document);
      final dir = await getApplicationDocumentsDirectory();
      final name = _currentFile != null
          ? p.basenameWithoutExtension(_currentFile!.path)
          : 'مستند';
      final pdfFile = File(p.join(dir.path, '$name.pdf'));
      await pdfFile.writeAsBytes(pdfBytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('تم تصدير PDF', style: GoogleFonts.cairo()),
            action: SnackBarAction(
              label: 'مشاركة',
              onPressed: () => Share.shareXFiles([XFile(pdfFile.path)]),
            ),
          ),
        );
      }
    } catch (e) {
      _snack('خطأ في التصدير: $e', error: true);
    } finally {
      setState(() => _saving = false);
    }
  }

  // ── Helpers ─────────────────────────────────────────────────────────────────

  void _snack(String msg, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.cairo()),
      backgroundColor: error ? Colors.red.shade700 : Colors.green.shade700,
    ));
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: _buildAppBar(),
        body: _loading
            ? const Center(child: CircularProgressIndicator(color: Color(0xFF2A5EBF)))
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
      backgroundColor: const Color(0xFF2A5EBF),
      foregroundColor: Colors.white,
      elevation: 0,
      title: Text(fileName,
          style: GoogleFonts.cairo(fontWeight: FontWeight.w700, color: Colors.white, fontSize: 17)),
      actions: [
        IconButton(
          icon: const Icon(Icons.folder_open_rounded),
          tooltip: S.wordEditorOpen,
          onPressed: _openFile,
        ),
        if (_saving)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Center(child: SizedBox(width: 20, height: 20,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))),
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
              case 'new':    _newDocument(); break;
              case 'saveAs': await _saveAs(); break;
              case 'pdf':    await _exportPdf(); break;
              case 'share':
                if (_currentFile != null) await Share.shareXFiles([XFile(_currentFile!.path)]);
                break;
            }
          },
          itemBuilder: (_) => [
            PopupMenuItem(value: 'new',    child: _menuRow(Icons.note_add_rounded,       S.wordEditorNew)),
            PopupMenuItem(value: 'saveAs', child: _menuRow(Icons.save_as_rounded,        S.wordEditorSaveAs)),
            PopupMenuItem(value: 'pdf',    child: _menuRow(Icons.picture_as_pdf_rounded, S.wordEditorExportPdf)),
            PopupMenuItem(value: 'share',  child: _menuRow(Icons.share_rounded,          S.wordEditorShare)),
          ],
        ),
      ],
    );
  }

  Widget _menuRow(IconData icon, String label) => Row(children: [
        Icon(icon, size: 20, color: const Color(0xFF2A5EBF)),
        const SizedBox(width: 10),
        Text(label, style: GoogleFonts.cairo()),
      ]);

  // ── Custom toolbar (no FlutterQuillLocalizations dependency) ────────────────

  String _selectedSize = '14';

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

  Widget _buildToolbar() {
    const blue = Color(0xFF2A5EBF);
    const grey = Color(0xFF757575);

    Widget tb(IconData icon, String tip, VoidCallback fn, {bool active = false}) =>
        Tooltip(
          message: tip,
          child: InkWell(
            onTap: fn,
            borderRadius: BorderRadius.circular(6),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
              child: Icon(icon, size: 22, color: active ? blue : grey),
            ),
          ),
        );

    Widget divider() => Container(
        width: 1, height: 24, color: Colors.grey.shade300,
        margin: const EdgeInsets.symmetric(horizontal: 4));

    final currentAlign = _ctrl.getSelectionStyle().attributes['align']?.value as String?;

    return Container(
      color: const Color(0xFFF8F9FA),
      child: Column(children: [
        // ── Row 1: Formatting ────────────────────────────────────────────────
        SizedBox(
          height: 42,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(children: [
              tb(Icons.format_bold, 'عريض', () => _toggleAttr(quill.Attribute.bold),
                  active: _isActive(quill.Attribute.bold)),
              tb(Icons.format_italic, 'مائل', () => _toggleAttr(quill.Attribute.italic),
                  active: _isActive(quill.Attribute.italic)),
              tb(Icons.format_underline, 'تسطير', () => _toggleAttr(quill.Attribute.underline),
                  active: _isActive(quill.Attribute.underline)),
              divider(),
              tb(Icons.format_align_right, 'يمين',   () => _setAlign('right'),
                  active: currentAlign == 'right'),
              tb(Icons.format_align_center, 'وسط',   () => _setAlign('center'),
                  active: currentAlign == 'center'),
              tb(Icons.format_align_left, 'يسار',    () => _setAlign('left'),
                  active: currentAlign == 'left'),
              divider(),
              tb(Icons.format_list_bulleted, 'قائمة', () => _toggleAttr(quill.Attribute.ul),
                  active: _isActive(quill.Attribute.ul)),
              tb(Icons.format_list_numbered, 'مرقّم', () => _toggleAttr(quill.Attribute.ol),
                  active: _isActive(quill.Attribute.ol)),
              divider(),
              tb(Icons.title, 'عنوان 1', () => _toggleAttr(quill.Attribute.h1),
                  active: _isActive(quill.Attribute.h1)),
              tb(Icons.text_fields, 'عنوان 2', () => _toggleAttr(quill.Attribute.h2),
                  active: _isActive(quill.Attribute.h2)),
              divider(),
              // Font size dropdown
              SizedBox(
                height: 32,
                child: DropdownButton<String>(
                  value: _selectedSize,
                  underline: const SizedBox(),
                  style: GoogleFonts.cairo(fontSize: 13, color: grey),
                  items: ['10', '12', '14', '16', '18', '24', '32']
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text('$s pt', style: GoogleFonts.cairo(fontSize: 13)),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v == null) return;
                    // Quill expects size as a CSS string like 'small','large','huge'
                    // or clear it to reset to default when '14' (default body size)
                    final sizeMap = {
                      '10': 'small', '12': 'small', '14': null,
                      '16': 'large', '18': 'large', '24': 'huge', '32': 'huge',
                    };
                    final qSize = sizeMap[v];
                    _ctrl.formatSelection(
                      quill.Attribute.fromKeyValue('size', qSize),
                    );
                    setState(() => _selectedSize = v);
                  },
                ),
              ),
            ]),
          ),
        ),
        // ── Row 2: Actions ───────────────────────────────────────────────────
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            tb(Icons.image_rounded, S.wordEditorInsertImg, _insertImage),
            tb(Icons.lightbulb_rounded, S.wordEditorSuggest, _analyzeSuggestions,
                active: _showSuggestions),
            tb(Icons.undo_rounded, 'تراجع', _ctrl.undo),
            tb(Icons.redo_rounded, 'إعادة', _ctrl.redo),
            tb(Icons.format_clear_rounded, 'مسح التنسيق', () {
              _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.bold, null));
              _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.italic, null));
              _ctrl.formatSelection(quill.Attribute.clone(quill.Attribute.underline, null));
              setState(() {});
            }),
          ]),
        ),
        const Divider(height: 1, thickness: 1),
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
        border: Border(top: BorderSide(color: Colors.amber.shade300, width: 1.5)),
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
                style: GoogleFonts.cairo(fontWeight: FontWeight.w700, fontSize: 13)),
            const SizedBox(width: 6),
            const Icon(Icons.lightbulb_rounded, color: Colors.amber, size: 18),
          ]),
        ),
        Expanded(
          child: _suggestions.isEmpty
              ? Center(child: Text(S.wordEditorNoSuggestions,
                  style: GoogleFonts.cairo(color: Colors.grey.shade600)))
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
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.05), blurRadius: 4)],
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
              style: GoogleFonts.cairo(fontSize: 11, color: Colors.black54, height: 1.4),
              textAlign: TextAlign.right,
              maxLines: 3,
              overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildStatusBar() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: const Color(0xFFF1F3F4),
      child: Row(children: [
        if (_currentFile != null)
          Expanded(
            child: Text(p.basename(_currentFile!.path),
                style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey.shade500),
                overflow: TextOverflow.ellipsis),
          ),
        Text('${S.wordEditorWords}: $_wordCount',
            style: GoogleFonts.cairo(fontSize: 11, color: Colors.grey.shade600)),
      ]),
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
          // Only safe attributes: bold/italic/underline avoid size/color which crash renderer
          if (rPr.findElements('w:b').isNotEmpty) attrs['bold'] = true;
          if (rPr.findElements('w:i').isNotEmpty) attrs['italic'] = true;
          if (rPr.findElements('w:u').isNotEmpty) attrs['underline'] = true;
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
    if (align == 'right')  paraAttrs['align'] = 'right';
    if (headingLevel != null) paraAttrs['header'] = headingLevel;

    delta.insert('\n', paraAttrs.isEmpty ? null : paraAttrs);
  }
}

// ── DOCX Writer ───────────────────────────────────────────────────────────────

class _DocxWriter {
  static Future<Uint8List> write(quill.Document doc) async {
    final delta = doc.toDelta();
    final paras = _deltaToParagraphs(delta);
    final docXml = _buildXml(paras);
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

  static String _buildXml(List<_Para> paras) {
    final sb = StringBuffer()
      ..write('<?xml version="1.0" encoding="UTF-8" standalone="yes"?>')
      ..write('<w:document '
          'xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" '
          'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
          '<w:body>');

    for (final para in paras) {
      sb.write('<w:p>');

      if (para.align != null || para.heading != null) {
        sb.write('<w:pPr>');
        if (para.heading != null) sb.write('<w:pStyle w:val="Heading${para.heading}"/>');
        if (para.align == 'center') sb.write('<w:jc w:val="center"/>');
        if (para.align == 'right')  sb.write('<w:jc w:val="right"/>');
        sb.write('</w:pPr>');
      }

      for (final run in para.runs) {
        sb.write('<w:r>');
        final hasProps = run.bold || run.italic || run.underline ||
            run.size != null || run.color != null;
        if (hasProps) {
          sb.write('<w:rPr>');
          if (run.bold)      sb.write('<w:b/>');
          if (run.italic)    sb.write('<w:i/>');
          if (run.underline) sb.write('<w:u w:val="single"/>');
          if (run.size != null) {
            final hp = (int.tryParse(run.size!.replaceAll('pt', '')) ?? 12) * 2;
            sb.write('<w:sz w:val="$hp"/><w:szCs w:val="$hp"/>');
          }
          if (run.color != null) {
            sb.write('<w:color w:val="${run.color!.replaceFirst('#', '')}"/>');
          }
          sb.write('</w:rPr>');
        }
        final esc = run.text
            .replaceAll('&', '&amp;')
            .replaceAll('<', '&lt;')
            .replaceAll('>', '&gt;');
        final needsSpace = esc.startsWith(' ') || esc.endsWith(' ');
        sb.write('<w:t${needsSpace ? ' xml:space="preserve"' : ''}>$esc</w:t>');
        sb.write('</w:r>');
      }

      sb.write('</w:p>');
    }

    sb.write('<w:sectPr/></w:body></w:document>');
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
</Types>''');

    add('_rels/.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1"
    Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument"
    Target="word/document.xml"/>
</Relationships>''');

    add('word/_rels/document.xml.rels', '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"/>''');

    add('word/document.xml', docXml);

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
        margin: const pw.EdgeInsets.all(40),
        textDirection: pw.TextDirection.rtl,
        build: (ctx) => _buildContent(delta),
      ),
    );

    return pdf.save();
  }

  static List<pw.Widget> _buildContent(qd.Delta delta) {
    final widgets = <pw.Widget>[];
    var spans = <pw.TextSpan>[];

    void flushLine(Map<dynamic, dynamic> paraAttrs) {
      if (spans.isEmpty) {
        widgets.add(pw.SizedBox(height: 10));
        return;
      }
      final isHeading = paraAttrs['header'] != null;
      widgets.add(pw.RichText(
        textDirection: pw.TextDirection.rtl,
        text: pw.TextSpan(
          children: spans,
          style: pw.TextStyle(fontSize: isHeading ? 18 : 12),
        ),
      ));
      widgets.add(pw.SizedBox(height: isHeading ? 12 : 6));
      spans = [];
    }

    for (final op in delta.toList()) {
      if (op.data is! String) continue;
      final text = op.data as String;
      final attrs = op.attributes ?? {};
      final lines = text.split('\n');

      for (int i = 0; i < lines.length; i++) {
        if (lines[i].isNotEmpty) {
          spans.add(pw.TextSpan(
            text: lines[i],
            style: pw.TextStyle(
              fontWeight: attrs['bold'] == true ? pw.FontWeight.bold : null,
              fontStyle: attrs['italic'] == true ? pw.FontStyle.italic : null,
              decoration: attrs['underline'] == true ? pw.TextDecoration.underline : null,
            ),
          ));
        }
        if (i < lines.length - 1) {
          flushLine(attrs);
        }
      }
    }

    if (spans.isNotEmpty) flushLine({});
    return widgets.isEmpty ? [pw.Text('')] : widgets;
  }
}

// ── Smart Analyzer ────────────────────────────────────────────────────────────

class _SmartAnalyzer {
  static List<_Suggestion> analyze(String text) {
    final suggestions = <_Suggestion>[];
    final words = text.trim().isEmpty ? <String>[] : text.trim().split(RegExp(r'\s+'));
    final sentences = text
        .split(RegExp(r'[.!?،؛]+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();

    // Statistics card (always shown)
    final readMins = (words.length / 200).ceil();
    suggestions.add(_Suggestion(
      icon: Icons.bar_chart_rounded,
      title: 'إحصائيات',
      body: '${words.length} كلمة • ${sentences.length} جملة\nالقراءة: ~$readMins دقيقة',
      color: const Color(0xFF2196F3),
    ));

    // Long sentences warning
    final longSents = sentences.where((s) => s.trim().split(' ').length > 30).length;
    if (longSents > 0) {
      suggestions.add(_Suggestion(
        icon: Icons.warning_amber_rounded,
        title: 'جمل طويلة',
        body: '$longSents جملة طويلة جداً.\nقسّمها لتحسين الوضوح.',
        color: Colors.orange,
      ));
    }

    // Too short
    if (words.length < 50 && words.isNotEmpty) {
      suggestions.add(_Suggestion(
        icon: Icons.edit_rounded,
        title: 'محتوى قصير',
        body: 'النص قصير. أضف تفاصيل أكثر\nلإثراء المحتوى.',
        color: Colors.purple,
      ));
    }

    // Repeated words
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
        body: '${repeated.join('، ')}\nنُوِّع في الألفاظ.',
        color: Colors.red.shade400,
      ));
    }

    // Formatting tip
    if (words.length > 200) {
      suggestions.add(_Suggestion(
        icon: Icons.format_list_bulleted_rounded,
        title: 'نصيحة تنسيق',
        body: 'النص طويل. استخدم العناوين\nوالقوائم لتسهيل القراءة.',
        color: const Color(0xFF009688),
      ));
    }

    // Praise for good content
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
  const _Suggestion({required this.icon, required this.title, required this.body, required this.color});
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
  final String? size;
  final String? color;
  const _Run({
    required this.text,
    this.bold = false,
    this.italic = false,
    this.underline = false,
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
  Widget build(BuildContext context, quill.EmbedContext embedContext) {
    final data = embedContext.node.value.data as String? ?? '';
    try {
      if (data.startsWith('data:')) {
        final base64Str = data.split(',').last;
        final bytes = base64Decode(base64Str);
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
    return const Icon(Icons.broken_image_rounded, size: 48, color: Colors.grey);
  }
}
