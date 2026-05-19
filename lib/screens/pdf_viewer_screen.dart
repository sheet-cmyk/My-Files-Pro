import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../l10n/strings.dart';
import '../services/mega_share_service.dart';

class PdfViewerScreen extends StatefulWidget {
  final File file;
  const PdfViewerScreen({super.key, required this.file});

  @override
  State<PdfViewerScreen> createState() => _PdfViewerScreenState();
}

class _PdfViewerScreenState extends State<PdfViewerScreen> with LocaleAware<PdfViewerScreen> {
  final _controller  = PdfViewerController();
  final _searchCtrl  = PdfTextSearchResult();
  bool  _showSearch  = false;
  final _textCtrl    = TextEditingController();
  int   _currentPage = 1;
  int   _totalPages  = 0;

  @override
  void dispose() {
    _textCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = p.basename(widget.file.path);
    return Scaffold(
      backgroundColor: Colors.grey.shade900,
      appBar: AppBar(
        backgroundColor: const Color(0xFFE8904A),
        foregroundColor: Colors.white,
        title: Text(name,
            style: GoogleFonts.cairo(fontSize: 13, fontWeight: FontWeight.w600),
            maxLines: 1,
            overflow: TextOverflow.ellipsis),
        actions: [
          if (_totalPages > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: Text('$_currentPage / $_totalPages',
                    style: GoogleFonts.cairo(fontSize: 12)),
              ),
            ),
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => setState(() => _showSearch = !_showSearch),
            tooltip: S.isAr ? 'بحث' : 'Search',
          ),
          IconButton(
            icon: const Icon(Icons.share_rounded),
            onPressed: () =>
                MegaShareHelper.shareFile(context, widget.file.path),
            tooltip: S.share,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert_rounded),
            onSelected: (v) => _handleMenu(v),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'first',
                child: Text(S.isAr ? 'الصفحة الأولى' : 'First page',
                    style: GoogleFonts.cairo()),
              ),
              PopupMenuItem(
                value: 'last',
                child: Text(S.isAr ? 'الصفحة الأخيرة' : 'Last page',
                    style: GoogleFonts.cairo()),
              ),
            ],
          ),
        ],
        bottom: _showSearch
            ? PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: _buildSearchBar(),
              )
            : null,
      ),
      body: SfPdfViewer.file(
        widget.file,
        controller: _controller,
        onPageChanged: (d) =>
            setState(() => _currentPage = d.newPageNumber),
        onDocumentLoaded: (d) =>
            setState(() => _totalPages = d.document.pages.count),
      ),
    );
  }

  Widget _buildSearchBar() => Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _textCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: S.isAr ? 'ابحث في الملف...' : 'Search in file...',
                hintStyle: const TextStyle(color: Colors.white54),
                border: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              onSubmitted: (v) {
                if (v.isNotEmpty) {
                  _searchCtrl.clear();
                  _controller.searchText(v);
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close_rounded, color: Colors.white),
            onPressed: () {
              _searchCtrl.clear();
              _textCtrl.clear();
              setState(() => _showSearch = false);
            },
          ),
        ]),
      );

  void _handleMenu(String value) {
    switch (value) {
      case 'first': _controller.jumpToPage(1);
      case 'last':  _controller.jumpToPage(_totalPages);
    }
  }
}
