import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import '../l10n/strings.dart';

class TxtEditorScreen extends StatefulWidget {
  final File file;
  const TxtEditorScreen({super.key, required this.file});

  @override
  State<TxtEditorScreen> createState() => _TxtEditorScreenState();
}

class _TxtEditorScreenState extends State<TxtEditorScreen> with LocaleAware<TxtEditorScreen> {
  late TextEditingController _ctrl;
  bool _loading   = true;
  bool _modified  = false;
  bool _saving    = false;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final text = await widget.file.readAsString();
      _ctrl.text = text;
    } catch (_) {
      _ctrl.text = '';
    }
    _ctrl.addListener(() => setState(() => _modified = true));
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await widget.file.writeAsString(_ctrl.text);
    if (!mounted) return;
    setState(() { _saving = false; _modified = false; });
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(S.isAr ? 'تم الحفظ' : 'Saved',
          style: GoogleFonts.cairo()),
      backgroundColor: Colors.green,
      duration: const Duration(seconds: 1),
    ));
  }

  Future<bool> _onPop() async {
    if (!_modified) return true;
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(S.isAr ? 'حفظ التغييرات؟' : 'Save changes?',
            style: GoogleFonts.cairo()),
        content: Text(S.isAr
            ? 'هل تريد حفظ التعديلات قبل الخروج؟'
            : 'Do you want to save before leaving?',
            style: GoogleFonts.cairo()),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(S.isAr ? 'تجاهل' : 'Discard',
                  style: GoogleFonts.cairo(color: Colors.red))),
          TextButton(
              onPressed: () => Navigator.pop(context, null),
              child: Text(S.cancel, style: GoogleFonts.cairo())),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE8904A)),
              child: Text(S.isAr ? 'حفظ' : 'Save',
                  style: GoogleFonts.cairo(color: Colors.white))),
        ],
      ),
    );
    if (result == null) return false;
    if (result) await _save();
    return true;
  }

  int get _wordCount =>
      _ctrl.text.trim().isEmpty ? 0 : _ctrl.text.trim().split(RegExp(r'\s+')).length;

  int get _lineCount => _ctrl.text.isEmpty ? 1 : '\n'.allMatches(_ctrl.text).length + 1;

  @override
  Widget build(BuildContext context) {
    final name = p.basename(widget.file.path);
    return PopScope(
      canPop: !_modified,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop) {
          final canLeave = await _onPop();
          if (canLeave && context.mounted) Navigator.pop(context);
        }
      },
      child: Directionality(
        textDirection: S.textDir,
        child: Scaffold(
          backgroundColor: const Color(0xFFFFFDE7),
          appBar: AppBar(
            backgroundColor: const Color(0xFFE8904A),
            foregroundColor: Colors.white,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(name,
                    style: GoogleFonts.cairo(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis),
                if (_modified)
                  Text(S.isAr ? '● غير محفوظ' : '● Unsaved',
                      style: GoogleFonts.cairo(
                          fontSize: 10, color: Colors.white70)),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.share_rounded),
                onPressed: () =>
                    Share.shareXFiles([XFile(widget.file.path)]),
                tooltip: S.share,
              ),
              if (_saving)
                const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                    width: 20, height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  ),
                )
              else
                IconButton(
                  icon: Icon(Icons.save_rounded,
                      color: _modified ? Colors.white : Colors.white54),
                  onPressed: _modified ? _save : null,
                  tooltip: S.isAr ? 'حفظ' : 'Save',
                ),
            ],
          ),
          body: _loading
              ? const Center(
                  child: CircularProgressIndicator(
                      color: Color(0xFFE8904A)))
              : Column(children: [
                  // Stats bar
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 6),
                    color: Colors.orange.withValues(alpha: 0.08),
                    child: Text(
                      S.isAr
                          ? '$_lineCount سطر • $_wordCount كلمة • ${_ctrl.text.length} حرف'
                          : '$_lineCount lines • $_wordCount words • ${_ctrl.text.length} chars',
                      style: GoogleFonts.cairo(
                          fontSize: 11, color: Colors.black45),
                      textAlign: TextAlign.start,
                    ),
                  ),
                  // Editor
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: TextField(
                        controller: _ctrl,
                        maxLines: null,
                        expands: true,
                        textAlignVertical: TextAlignVertical.top,
                        style: GoogleFonts.notoSansArabic(
                            fontSize: 15, height: 1.7, color: Colors.black87),
                        textDirection: S.textDir,
                        decoration: InputDecoration(
                          border: InputBorder.none,
                          hintText: S.isAr
                              ? 'ابدأ الكتابة هنا...'
                              : 'Start typing here...',
                          hintStyle: GoogleFonts.cairo(
                              color: Colors.black26, fontSize: 15),
                        ),
                      ),
                    ),
                  ),
                ]),
          // Quick action toolbar
          bottomNavigationBar: Container(
            color: Colors.white,
            padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(children: [
              _toolBtn(Icons.undo_rounded, S.isAr ? 'تراجع' : 'Undo',
                  () { _ctrl.text = _ctrl.text; }),
              _toolBtn(Icons.select_all_rounded, S.isAr ? 'تحديد الكل' : 'Select all',
                  () => _ctrl.selection = TextSelection(
                      baseOffset: 0,
                      extentOffset: _ctrl.text.length)),
              _toolBtn(Icons.wrap_text_rounded, S.isAr ? 'مسح' : 'Clear', () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (_) => AlertDialog(
                    content: Text(
                        S.isAr ? 'مسح كل النص؟' : 'Clear all text?',
                        style: GoogleFonts.cairo()),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(S.cancel, style: GoogleFonts.cairo())),
                      TextButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: Text(S.isAr ? 'مسح' : 'Clear',
                              style: GoogleFonts.cairo(color: Colors.red))),
                    ],
                  ),
                );
                if (ok == true) _ctrl.clear();
              }),
              const Spacer(),
              ElevatedButton.icon(
                onPressed: _modified ? _save : null,
                icon: const Icon(Icons.save_rounded, size: 18),
                label: Text(S.isAr ? 'حفظ' : 'Save',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w600)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE8904A),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.grey.shade200,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 8),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _toolBtn(IconData icon, String tip, VoidCallback fn) =>
      IconButton(
        icon: Icon(icon, size: 20),
        tooltip: tip,
        onPressed: fn,
        color: Colors.black54,
      );
}
