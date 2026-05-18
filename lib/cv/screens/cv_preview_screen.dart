import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import '../models/cv_model.dart';
import '../providers/cv_provider.dart';
import '../services/cv_pdf_service.dart';

class CvPreviewScreen extends StatelessWidget {
  const CvPreviewScreen({super.key});

  String _fileName(CvData d) {
    final name = d.name.trim().replaceAll(' ', '_');
    return 'Lebenslauf${name.isNotEmpty ? '_$name' : ''}.pdf';
  }

  Future<void> _saveToDevice(BuildContext context, CvData data) async {
    try {
      final bytes = await CvPdfService.generate(data);
      final dir   = await getApplicationDocumentsDirectory();
      final file  = File('${dir.path}/${_fileName(data)}');
      await file.writeAsBytes(bytes);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('تم الحفظ: ${file.path}',
            style: GoogleFonts.cairo()),
        backgroundColor: Colors.green,
        duration: const Duration(seconds: 3),
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('خطأ في الحفظ: $e', style: GoogleFonts.cairo()),
        backgroundColor: Colors.red,
      ));
    }
  }

  Future<void> _shareFile(BuildContext context, CvData data) async {
    try {
      final bytes = await CvPdfService.generate(data);
      final dir   = await getTemporaryDirectory();
      final file  = File('${dir.path}/${_fileName(data)}');
      await file.writeAsBytes(bytes);
      await Share.shareXFiles([XFile(file.path)],
          subject: 'Lebenslauf – ${data.name}');
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('خطأ في المشاركة: $e', style: GoogleFonts.cairo()),
        backgroundColor: Colors.red,
      ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = context.read<CvProvider>().data;
    final tmpl = kCvTemplates[data.templateIndex];
    final accent = Color(tmpl.accentColor);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        appBar: AppBar(
          backgroundColor: Color(tmpl.primaryColor),
          foregroundColor: Colors.white,
          title: Text('معاينة السيرة الذاتية',
              style: GoogleFonts.cairo(fontWeight: FontWeight.w800)),
          actions: [
            // Save
            IconButton(
              tooltip: 'حفظ PDF',
              icon: const Icon(Icons.download_rounded),
              onPressed: () => _saveToDevice(context, data),
            ),
            // Share
            IconButton(
              tooltip: 'مشاركة',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => _shareFile(context, data),
            ),
            // Print
            IconButton(
              tooltip: 'طباعة',
              icon: const Icon(Icons.print_rounded),
              onPressed: () async {
                final bytes = await CvPdfService.generate(data);
                await Printing.layoutPdf(onLayout: (_) => bytes);
              },
            ),
          ],
        ),

        body: PdfPreview(
          build: (_) => CvPdfService.generate(data),
          allowPrinting: true,
          allowSharing: true,
          canChangePageFormat: false,
          canChangeOrientation: false,
          pdfFileName: _fileName(data),
          initialPageFormat: PdfPageFormat.a4,
          previewPageMargin: const EdgeInsets.all(12),
          scrollViewDecoration: BoxDecoration(
            color: Colors.grey.shade200,
          ),
          actions: [
            // Bottom save button inside the preview
            PdfPreviewAction(
              icon: const Icon(Icons.save_alt_rounded),
              onPressed: (ctx, build, format) async {
                await build(format);
                await _saveToDevice(ctx, data);
              },
            ),
          ],
        ),

        // Bottom action bar
        bottomNavigationBar: Container(
          padding: EdgeInsets.only(
            left: 16, right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 12,
            top: 12,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 12,
                  offset: const Offset(0, -4)),
            ],
          ),
          child: Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _saveToDevice(context, data),
                icon: Icon(Icons.save_rounded, color: accent),
                label: Text('حفظ PDF',
                    style: GoogleFonts.cairo(
                        fontWeight: FontWeight.w700, color: accent)),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: accent),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => _shareFile(context, data),
                icon: const Icon(Icons.share_rounded),
                label: Text('مشاركة',
                    style: GoogleFonts.cairo(fontWeight: FontWeight.w700)),
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
