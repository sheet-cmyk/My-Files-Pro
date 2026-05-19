import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_mlkit_document_scanner/google_mlkit_document_scanner.dart';
import 'package:image/image.dart' as img;
import 'package:open_file/open_file.dart';
import 'package:pdf/pdf.dart' as pw_format;
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';
import '../services/storage_service.dart';
import '../l10n/strings.dart';

// ─── Filter ───────────────────────────────────────────────────────────────────

enum _Filter { none, grayscale, bw, clear, natural }

extension _FilterX on _Filter {
  String get label {
    switch (this) {
      case _Filter.none:      return S.filterNone;
      case _Filter.grayscale: return S.filterGrayscale;
      case _Filter.bw:        return 'B & W';
      case _Filter.clear:     return S.filterClear;
      case _Filter.natural:   return S.filterNatural;
    }
  }

  ColorFilter get colorMatrix {
    switch (this) {
      case _Filter.none:
        return const ColorFilter.matrix(
            [1,0,0,0,0, 0,1,0,0,0, 0,0,1,0,0, 0,0,0,1,0]);
      case _Filter.grayscale:
        return const ColorFilter.matrix([
          .2126,.7152,.0722,0,0,
          .2126,.7152,.0722,0,0,
          .2126,.7152,.0722,0,0,
          0,0,0,1,0]);
      case _Filter.bw:
        return const ColorFilter.matrix([
          .851,2.865,.289,0,-130,
          .851,2.865,.289,0,-130,
          .851,2.865,.289,0,-130,
          0,0,0,1,0]);
      case _Filter.clear:
        return const ColorFilter.matrix([
          .638,2.146,.217,0,-80,
          .638,2.146,.217,0,-80,
          .638,2.146,.217,0,-80,
          0,0,0,1,0]);
      case _Filter.natural:
        return const ColorFilter.matrix(
            [1.2,0,0,0,-15, 0,1.2,0,0,-15, 0,0,1.2,0,-15, 0,0,0,1,0]);
    }
  }
}

// ─── Isolate: apply permanent filter for saving ───────────────────────────────

Uint8List _applyFilterIso(Map<String, dynamic> p) {
  var image = img.decodeImage(p['bytes'] as Uint8List)!;
  switch (p['filter'] as int) {
    case 1: // grayscale
      image = img.grayscale(image);
      break;
    case 2: // B&W — high contrast for text clarity
      image = img.grayscale(image);
      image = img.adjustColor(image, contrast: 3.5, brightness: 1.15);
      break;
    case 3: // clear — document-style sharpening
      image = img.grayscale(image);
      image = img.adjustColor(image, contrast: 2.4, brightness: 1.08);
      break;
    case 4: // natural — slight boost
      image = img.adjustColor(image, contrast: 1.3, brightness: 1.05);
      break;
    default: // none — keep original
      break;
  }
  return Uint8List.fromList(img.encodeJpg(image, quality: 93));
}

// ─── Screen ───────────────────────────────────────────────────────────────────

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});
  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen> with LocaleAware<CameraScreen> {
  late final DocumentScanner _mlScanner;

  // Collected pages (after filter applied)
  final List<Uint8List> _pages = [];

  // Current page being edited
  Uint8List? _rawBytes;   // ML Kit output (auto-cropped)
  Uint8List? _baseBytes;  // currently displayed (raw or filtered)
  _Filter _filter = _Filter.clear;
  bool _showOriginal = false;

  bool _isScanning   = false;
  bool _isProcessing = false;
  bool _isSaving     = false;

  @override
  void initState() {
    super.initState();
    _mlScanner = DocumentScanner(
      options: DocumentScannerOptions(
        documentFormat: DocumentFormat.jpeg,
        mode: ScannerMode.base, // ML Kit handles corner detection & crop
        isGalleryImport: true,
        pageLimit: 1,
      ),
    );
  }

  @override
  void dispose() {
    _mlScanner.close();
    super.dispose();
  }

  // ─── Scan ─────────────────────────────────────────────────────────────────

  Future<void> _scan() async {
    if (_isScanning) return;
    setState(() => _isScanning = true);
    try {
      final result = await _mlScanner.scanDocument();
      if (!mounted) return;
      if (result.images.isEmpty) {
        setState(() => _isScanning = false);
        return;
      }
      final bytes = await File(result.images.first).readAsBytes();
      if (!mounted) return;
      setState(() {
        _rawBytes  = bytes;
        _baseBytes = bytes;
        _filter    = _Filter.clear;
        _showOriginal = false;
        _isScanning = false;
      });
      _applyFilter(_Filter.clear);
    } catch (e) {
      if (mounted) {
        setState(() => _isScanning = false);
        _snack('$e', err: true);
      }
    }
  }

  // ─── Filter ───────────────────────────────────────────────────────────────

  Future<void> _applyFilter(_Filter f) async {
    if (_rawBytes == null) return;
    setState(() { _filter = f; _showOriginal = false; _isProcessing = true; });
    Uint8List result;
    if (f == _Filter.none) {
      result = _rawBytes!;
    } else {
      result = await compute(_applyFilterIso, {'bytes': _rawBytes!, 'filter': f.index});
    }
    if (mounted) setState(() { _baseBytes = result; _isProcessing = false; });
  }

  // ─── Page management ──────────────────────────────────────────────────────

  void _addPage() {
    if (_baseBytes == null) return;
    setState(() {
      _pages.add(_baseBytes!);
      _rawBytes = null;
      _baseBytes = null;
    });
  }

  void _discard() => setState(() { _rawBytes = null; _baseBytes = null; });

  // ─── Save ─────────────────────────────────────────────────────────────────

  Future<void> _savePage() async {
    if (_baseBytes == null) return;
    await _showSaveDialog([..._pages, _baseBytes!], clearAll: true);
  }

  Future<void> _savePdf() async {
    if (_pages.isEmpty) return;
    await _showSaveDialog(List.from(_pages), clearAll: true);
  }

  Future<void> _showSaveDialog(List<Uint8List> pages,
      {bool clearAll = false}) async {
    final folders = await StorageService.getFolders();
    if (!mounted) return;

    Directory? chosen;
    String? pickedPath;
    final nameCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Directionality(
          textDirection: S.textDir,
          child: AlertDialog(
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(22)),
            backgroundColor: const Color(0xFFF5C88A),
            title: Text(
                '${S.savePdfTitle} (${pages.length} ${S.pageUnit})',
                style: GoogleFonts.cairo(fontWeight: FontWeight.w800)),
            content: SizedBox(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    textDirection: S.textDir,
                    style: GoogleFonts.cairo(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: S.fileNameHint,
                      hintStyle: GoogleFonts.cairo(
                          color: Colors.black38, fontSize: 13),
                      suffixText: '.pdf',
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.7),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(S.chooseFolder,
                      style: GoogleFonts.cairo(
                          fontSize: 13, color: Colors.black54)),
                  const SizedBox(height: 6),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 200),
                    child: ListView(
                      shrinkWrap: true,
                      children: folders.map((dir) {
                        final name = StorageService.basename(dir.path);
                        final emoji =
                            StorageService.folderEmojis[name] ?? '📁';
                        final sel = pickedPath == dir.path;
                        return GestureDetector(
                          onTap: () {
                            chosen = dir;
                            setLocal(() => pickedPath = dir.path);
                          },
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 5),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: sel
                                  ? const Color(0xFF1565C0)
                                  : Colors.white.withValues(alpha: 0.55),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(children: [
                              Text(emoji,
                                  style: const TextStyle(fontSize: 18)),
                              const SizedBox(width: 8),
                              Expanded(
                                  child: Text(S.folderDisplayName(name),
                                      style: GoogleFonts.cairo(
                                          fontWeight: FontWeight.w700,
                                          color: sel
                                              ? Colors.white
                                              : Colors.black87))),
                              if (sel)
                                const Icon(Icons.check_rounded,
                                    color: Colors.white, size: 18),
                            ]),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(S.cancel,
                      style:
                          GoogleFonts.cairo(color: Colors.black54))),
              ElevatedButton(
                onPressed:
                    chosen == null ? null : () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0)),
                child: Text(S.save,
                    style: GoogleFonts.cairo(
                        color: Colors.white,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );

    if (chosen == null || !mounted) return;
    setState(() => _isSaving = true);
    try {
      final doc = pw.Document();
      for (final pageBytes in pages) {
        final pwImg = pw.MemoryImage(pageBytes);
        final iW = (pwImg.width ?? 595).toDouble();
        final iH = (pwImg.height ?? 842).toDouble();
        const a4 = 841.89;
        final s = a4 / (iW > iH ? iW : iH);
        doc.addPage(pw.Page(
          pageFormat: pw_format.PdfPageFormat(iW * s, iH * s),
          margin: pw.EdgeInsets.zero,
          build: (_) => pw.Image(pwImg, fit: pw.BoxFit.fill),
        ));
      }
      final pdfBytes = await doc.save();
      final raw  = nameCtrl.text.trim();
      final name = raw.isEmpty
          ? StorageService.generateName('scan', 'pdf')
          : raw.toLowerCase().endsWith('.pdf') ? raw : '$raw.pdf';
      final saved =
          await StorageService.saveBytes(chosen!.path, name, pdfBytes);
      if (mounted) {
        setState(() {
          if (clearAll) {
            _pages.clear();
            _rawBytes = null;
            _baseBytes = null;
          }
          _isSaving = false;
        });
        _showResultSheet(saved.path, StorageService.basename(chosen!.path));
      }
    } catch (e) {
      _snack('${S.saveError}$e', err: true);
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _showResultSheet(String path, String folder) async {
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
              width: 56, height: 56,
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
            Text('${S.inFolder} "$folder"',
                style: GoogleFonts.cairo(
                    fontSize: 13, color: Colors.black54)),
            const SizedBox(height: 24),
            Row(children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await Share.shareXFiles([XFile(path)],
                        subject: StorageService.basename(path));
                  },
                  icon: const Icon(Icons.share_rounded,
                      color: Colors.white),
                  label: Text(S.share,
                      style: GoogleFonts.cairo(
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    padding:
                        const EdgeInsets.symmetric(vertical: 14),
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
                          fontWeight: FontWeight.w700,
                          color: Colors.white)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5C35CC),
                    padding:
                        const EdgeInsets.symmetric(vertical: 14),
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

  void _snack(String msg, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.cairo()),
      backgroundColor: err ? Colors.red : Colors.green,
      duration: const Duration(seconds: 2),
    ));
  }

  // ─── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFF09090F),
        body: SafeArea(
          child: Stack(children: [
            _baseBytes != null ? _buildFilterUI() : _buildHomeUI(),
            if (_isProcessing || _isSaving)
              Positioned.fill(
                child: Container(
                  color: Colors.black.withValues(alpha: 0.72),
                  child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const CircularProgressIndicator(
                          color: Color(0xFF4A90D9)),
                      const SizedBox(height: 16),
                      Text(
                          _isSaving ? S.creatingPdf : S.processing,
                          style: GoogleFonts.cairo(
                              color: Colors.white, fontSize: 16)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  // ─── Home UI ──────────────────────────────────────────────────────────────

  Widget _buildHomeUI() {
    return Column(children: [
      // Top bar
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(children: [
          _CircleBtn(Icons.close_rounded, () => Navigator.pop(context)),
          const Spacer(),
          Text(S.scanner,
              style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w700)),
          const Spacer(),
          _pages.isNotEmpty
              ? GestureDetector(
                  onTap: _savePdf,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                        color: const Color(0xFF1565C0),
                        borderRadius: BorderRadius.circular(12)),
                    child: Text('PDF (${_pages.length})',
                        style: GoogleFonts.cairo(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                )
              : const SizedBox(width: 60),
        ]),
      ),

      Expanded(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          // Page thumbnails
          if (_pages.isNotEmpty) ...[
            SizedBox(
              height: 120,
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                scrollDirection: Axis.horizontal,
                reverse: true,
                itemCount: _pages.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => Stack(children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.memory(_pages[i],
                        width: 80, height: 110, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 4, right: 4,
                    child: Container(
                      width: 22, height: 22,
                      decoration: const BoxDecoration(
                          color: Color(0xFF1565C0), shape: BoxShape.circle),
                      child: Center(
                          child: Text('${i + 1}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold))),
                    ),
                  ),
                  Positioned(
                    bottom: 4, left: 4,
                    child: GestureDetector(
                      onTap: () => setState(() => _pages.removeAt(i)),
                      child: Container(
                        width: 22, height: 22,
                        decoration: BoxDecoration(
                            color: Colors.red.shade600,
                            shape: BoxShape.circle),
                        child: const Icon(Icons.close,
                            color: Colors.white, size: 13),
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 36),
          ],

          // Main scan button
          GestureDetector(
            onTap: _isScanning ? null : _scan,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 116, height: 116,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF1565C0), Color(0xFF4A90D9)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: const Color(0xFF4A90D9).withValues(alpha: 0.45),
                      blurRadius: 30,
                      spreadRadius: 2)
                ],
              ),
              child: _isScanning
                  ? const Center(
                      child: CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 3))
                  : const Icon(Icons.document_scanner_rounded,
                      color: Colors.white, size: 54),
            ),
          ),
          const SizedBox(height: 20),
          Text(S.scanner,
              style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 40),
            child: Text(S.scannerDesc,
                style: GoogleFonts.cairo(color: Colors.white54, fontSize: 13),
                textAlign: TextAlign.center),
          ),

          // ML Kit badge
          const SizedBox(height: 28),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                  color: Colors.white.withValues(alpha: 0.12)),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.auto_fix_high_rounded,
                  color: Color(0xFF4A90D9), size: 15),
              const SizedBox(width: 6),
              Text('Powered by Google ML Kit',
                  style: GoogleFonts.cairo(
                      color: Colors.white38, fontSize: 11)),
            ]),
          ),
        ]),
      ),
    ]);
  }

  // ─── Filter UI ────────────────────────────────────────────────────────────

  Widget _buildFilterUI() {
    final display = _showOriginal ? _Filter.none : _filter;
    return Column(children: [
      // Top bar
      Container(
        padding: const EdgeInsets.fromLTRB(8, 10, 16, 8),
        color: const Color(0xFF1A1A2E),
        child: Row(children: [
          IconButton(
              icon: const Icon(Icons.close_rounded, color: Colors.white),
              onPressed: _discard),
          const Spacer(),
          Text(S.scanner,
              style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700)),
          const Spacer(),
          _pages.isNotEmpty
              ? Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                      color: const Color(0xFF1565C0),
                      borderRadius: BorderRadius.circular(12)),
                  child: Text('${_pages.length} ${S.pageUnit}',
                      style: GoogleFonts.cairo(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w700)),
                )
              : const SizedBox(width: 48),
        ]),
      ),

      // Preview
      Expanded(
        child: Container(
          color: const Color(0xFF0A0A14),
          child: ColorFiltered(
            colorFilter: display.colorMatrix,
            child: Image.memory(_baseBytes!, fit: BoxFit.contain),
          ),
        ),
      ),

      // Original toggle
      Container(
        color: const Color(0xFF0F0F1A),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Center(
          child: GestureDetector(
            onTap: () => setState(() => _showOriginal = !_showOriginal),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: _showOriginal
                    ? Colors.white.withValues(alpha: 0.2)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: Colors.white.withValues(alpha: 0.35)),
              ),
              child: Text(S.viewOriginal,
                  style: GoogleFonts.cairo(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
            ),
          ),
        ),
      ),

      // Filter chips
      Container(
        color: const Color(0xFF0F0F1A),
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 10),
        child: SizedBox(
          height: 115,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: _Filter.values.map((f) {
              final sel = _filter == f && !_showOriginal;
              return GestureDetector(
                onTap: _isProcessing ? null : () => _applyFilter(f),
                child: Container(
                  width: 75,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      decoration: BoxDecoration(
                        border: Border.all(
                            color: sel
                                ? const Color(0xFFFAC63D)
                                : Colors.transparent,
                            width: 2.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: ColorFiltered(
                          colorFilter: f.colorMatrix,
                          child: Image.memory(_baseBytes!,
                              width: 65, height: 85, fit: BoxFit.cover),
                        ),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(f.label,
                        style: GoogleFonts.cairo(
                            color: sel
                                ? const Color(0xFFFAC63D)
                                : Colors.white70,
                            fontSize: 11,
                            fontWeight: sel
                                ? FontWeight.w700
                                : FontWeight.w500),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis),
                  ]),
                ),
              );
            }).toList(),
          ),
        ),
      ),

      // Actions
      Container(
        color: const Color(0xFF1A1A2E),
        padding: EdgeInsets.fromLTRB(
            16, 12, 16, MediaQuery.of(context).padding.bottom + 12),
        child: Row(children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _isProcessing ? null : _addPage,
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Colors.white54),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.add_rounded,
                  color: Colors.white, size: 20),
              label: Text(S.addScan,
                  style: GoogleFonts.cairo(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: ElevatedButton.icon(
              onPressed: _isProcessing ? null : _savePage,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A90D9),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
              icon: const Icon(Icons.save_rounded,
                  color: Colors.white, size: 20),
              label: Text(S.save,
                  style: GoogleFonts.cairo(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16)),
            ),
          ),
        ]),
      ),
    ]);
  }
}

// ─── Helpers ──────────────────────────────────────────────────────────────────

class _CircleBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _CircleBtn(this.icon, this.onTap);

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 42, height: 42,
          decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle),
          child: Icon(icon, color: Colors.white, size: 22),
        ),
      );
}
