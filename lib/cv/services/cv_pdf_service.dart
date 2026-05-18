import 'dart:io';
import 'dart:typed_data';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../models/cv_model.dart';

// ── Entry point ───────────────────────────────────────────────────────────────

class CvPdfService {
  // Semi-transparent whites (pdf package has no PdfColors.whiteXX)
  static const _w30 = PdfColor(1, 1, 1, 0.30);
  static const _w60 = PdfColor(1, 1, 1, 0.60);
  static const _w70 = PdfColor(1, 1, 1, 0.70);
  static const _w80 = PdfColor(1, 1, 1, 0.80);
  static Future<Uint8List> generate(CvData data) async {
    final regular = await PdfGoogleFonts.cairoRegular();
    final bold    = await PdfGoogleFonts.cairoBold();
    final medium  = await PdfGoogleFonts.cairoSemiBold();

    switch (data.templateIndex) {
      case 1:  return _template1(data, regular, bold, medium);
      case 2:  return _template2(data, regular, bold, medium);
      case 3:  return _template3(data, regular, bold, medium);
      case 4:  return _template4(data, regular, bold, medium);
      default: return _template0(data, regular, bold, medium);
    }
  }

  // ── Photo loader ────────────────────────────────────────────────────────────

  static pw.MemoryImage? _photo(String? path) {
    if (path == null) return null;
    try {
      return pw.MemoryImage(File(path).readAsBytesSync());
    } catch (_) {
      return null;
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  // Template 0 — Klassisch Blau
  // Two-column: navy header | blue sidebar (left) + white main (right)
  // ══════════════════════════════════════════════════════════════════════════

  static Future<Uint8List> _template0(
      CvData d, pw.Font f, pw.Font b, pw.Font m) async {
    const primary = PdfColor.fromInt(0xFF1B3A6B);
    const accent  = PdfColor.fromInt(0xFF2563EB);
    const sidebar = PdfColor.fromInt(0xFFEEF2FF);
    const white   = PdfColors.white;

    final photo = _photo(d.photoPath);
    final doc   = pw.Document();

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Column(children: [
        // ── Header ──────────────────────────────────────────────────────────
        pw.Container(
          color: primary,
          padding: const pw.EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (photo != null) ...[
                pw.Container(
                  width: 68, height: 68,
                  decoration: const pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    color: white,
                  ),
                  child: pw.ClipOval(
                    child: pw.Image(photo, fit: pw.BoxFit.cover,
                        width: 68, height: 68),
                  ),
                ),
                pw.SizedBox(width: 16),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(d.name,
                        style: pw.TextStyle(
                            font: b, fontSize: 22, color: white)),
                    if (d.jobTitle.isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(d.jobTitle,
                          style: pw.TextStyle(
                              font: f, fontSize: 12, color: _w70)),
                    ],
                  ],
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  if (d.email.isNotEmpty)
                    _iconText('✉', d.email, f, 9, _w70),
                  if (d.phone.isNotEmpty)
                    _iconText('✆', d.phone, f, 9, _w70),
                  if (d.city.isNotEmpty)
                    _iconText('⌂', '${d.city}${d.country.isNotEmpty ? ', ${d.country}' : ''}',
                        f, 9, _w70),
                ],
              ),
            ],
          ),
        ),

        // ── Body: sidebar + main ─────────────────────────────────────────────
        pw.Expanded(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Left sidebar
              pw.Container(
                width: 152,
                color: sidebar,
                padding: const pw.EdgeInsets.all(14),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (d.birthDate.isNotEmpty) ...[
                      _t0SideHead('Persönliche Daten', b, primary),
                      pw.SizedBox(height: 5),
                      _sideText('Geb. ${d.birthDate}', f, PdfColors.grey800),
                      pw.SizedBox(height: 12),
                    ],
                    if (d.skills.isNotEmpty) ...[
                      _t0SideHead('Fähigkeiten', b, primary),
                      pw.SizedBox(height: 6),
                      ...d.skills.where((s) => s.isNotEmpty).map(
                            (s) => _bullet0(s, f, accent),
                          ),
                      pw.SizedBox(height: 12),
                    ],
                    if (d.languages.isNotEmpty) ...[
                      _t0SideHead('Sprachen', b, primary),
                      pw.SizedBox(height: 6),
                      ...d.languages.map((l) => _langRow0(l, f, b, accent)),
                      pw.SizedBox(height: 12),
                    ],
                    if (d.certificates.isNotEmpty) ...[
                      _t0SideHead('Zertifikate', b, primary),
                      pw.SizedBox(height: 6),
                      ...d.certificates.where((c) => c.isNotEmpty).map(
                            (c) => _bullet0(c, f, accent),
                          ),
                    ],
                  ],
                ),
              ),

              // Right main
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (d.profile.isNotEmpty) ...[
                        _t0MainHead('Profil', b, f, primary),
                        pw.SizedBox(height: 5),
                        pw.Text(d.profile,
                            style: pw.TextStyle(
                                font: f, fontSize: 9.5, color: PdfColors.grey800,
                                lineSpacing: 2)),
                        pw.SizedBox(height: 13),
                      ],
                      if (d.experience.isNotEmpty) ...[
                        _t0MainHead('Berufserfahrung', b, f, primary),
                        pw.SizedBox(height: 6),
                        ...d.experience.map((e) => _expBlock(e, f, b, m, accent)),
                      ],
                      if (d.education.isNotEmpty) ...[
                        _t0MainHead('Ausbildung', b, f, primary),
                        pw.SizedBox(height: 6),
                        ...d.education.map((e) => _eduBlock(e, f, b, m, accent)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ]),
    ));
    return doc.save();
  }

  static pw.Widget _t0SideHead(String t, pw.Font b, PdfColor c) =>
      pw.Text(t.toUpperCase(),
          style: pw.TextStyle(font: b, fontSize: 8.5, color: c,
              letterSpacing: 1));

  static pw.Widget _t0MainHead(String t, pw.Font b, pw.Font f, PdfColor c) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(t.toUpperCase(),
            style: pw.TextStyle(font: b, fontSize: 10, color: c,
                letterSpacing: 1.2)),
        pw.SizedBox(height: 3),
        pw.Divider(color: c, height: 1, thickness: 1.5),
        pw.SizedBox(height: 4),
      ]);

  // ══════════════════════════════════════════════════════════════════════════
  // Template 1 — Modern Dunkel
  // Dark sidebar (left) with purple accents, light main area
  // ══════════════════════════════════════════════════════════════════════════

  static Future<Uint8List> _template1(
      CvData d, pw.Font f, pw.Font b, pw.Font m) async {
    const side    = PdfColor.fromInt(0xFF1E293B);
    const main_bg = PdfColors.white;
    const accent  = PdfColor.fromInt(0xFF7C3AED);
    const white   = PdfColors.white;
    const grey700 = PdfColors.grey700;

    final photo = _photo(d.photoPath);
    final doc   = pw.Document();

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // ── Dark sidebar ─────────────────────────────────────────────────
          pw.Container(
            width: 158,
            color: side,
            padding: const pw.EdgeInsets.all(16),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Photo
                if (photo != null) ...[
                  pw.Center(
                    child: pw.Container(
                      width: 76, height: 76,
                      decoration: pw.BoxDecoration(
                        shape: pw.BoxShape.circle,
                        border: pw.Border.all(color: accent, width: 2),
                      ),
                      child: pw.ClipOval(
                          child: pw.Image(photo,
                              fit: pw.BoxFit.cover, width: 76, height: 76)),
                    ),
                  ),
                  pw.SizedBox(height: 10),
                ],
                pw.Text(d.name,
                    style: pw.TextStyle(font: b, fontSize: 14, color: white)),
                if (d.jobTitle.isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text(d.jobTitle,
                      style: pw.TextStyle(
                          font: f, fontSize: 9, color: _w60)),
                ],
                pw.SizedBox(height: 14),
                pw.Divider(color: accent, thickness: 1.5, height: 1),
                pw.SizedBox(height: 14),

                // Kontakt
                _t1SideHead('KONTAKT', b, accent),
                pw.SizedBox(height: 6),
                if (d.email.isNotEmpty) _sideText(d.email, f, _w70),
                if (d.phone.isNotEmpty) _sideText(d.phone, f, _w70),
                if (d.city.isNotEmpty)
                  _sideText('${d.city}, ${d.country}', f, _w70),
                if (d.birthDate.isNotEmpty)
                  _sideText('Geb. ${d.birthDate}', f, _w70),
                pw.SizedBox(height: 14),

                // Fähigkeiten
                if (d.skills.isNotEmpty) ...[
                  _t1SideHead('FÄHIGKEITEN', b, accent),
                  pw.SizedBox(height: 6),
                  ...d.skills.where((s) => s.isNotEmpty).map(
                        (s) => _bullet1(s, f, accent),
                      ),
                  pw.SizedBox(height: 14),
                ],

                // Sprachen
                if (d.languages.isNotEmpty) ...[
                  _t1SideHead('SPRACHEN', b, accent),
                  pw.SizedBox(height: 6),
                  ...d.languages.map((l) => _langRow1(l, f, b, accent)),
                ],
              ],
            ),
          ),

          // ── Main area ────────────────────────────────────────────────────
          pw.Expanded(
            child: pw.Container(
              color: main_bg,
              padding: const pw.EdgeInsets.fromLTRB(18, 18, 16, 12),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (d.profile.isNotEmpty) ...[
                    _t1MainHead('Profil', b, accent),
                    pw.SizedBox(height: 6),
                    pw.Text(d.profile,
                        style: pw.TextStyle(
                            font: f, fontSize: 9.5, color: grey700,
                            lineSpacing: 2)),
                    pw.SizedBox(height: 14),
                  ],
                  if (d.experience.isNotEmpty) ...[
                    _t1MainHead('Berufserfahrung', b, accent),
                    pw.SizedBox(height: 6),
                    ...d.experience.map((e) => _expBlock(e, f, b, m, accent)),
                  ],
                  if (d.education.isNotEmpty) ...[
                    _t1MainHead('Ausbildung', b, accent),
                    pw.SizedBox(height: 6),
                    ...d.education.map((e) => _eduBlock(e, f, b, m, accent)),
                  ],
                  if (d.certificates.isNotEmpty) ...[
                    _t1MainHead('Zertifikate', b, accent),
                    pw.SizedBox(height: 6),
                    ...d.certificates.where((c) => c.isNotEmpty).map(
                          (c) => pw.Padding(
                            padding: const pw.EdgeInsets.only(bottom: 3),
                            child: pw.Row(children: [
                              pw.Container(
                                  width: 5, height: 5,
                                  decoration: pw.BoxDecoration(
                                      color: accent, shape: pw.BoxShape.circle)),
                              pw.SizedBox(width: 8),
                              pw.Text(c,
                                  style: pw.TextStyle(
                                      font: f, fontSize: 9.5, color: grey700)),
                            ]),
                          ),
                        ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ));
    return doc.save();
  }

  static pw.Widget _t1SideHead(String t, pw.Font b, PdfColor c) =>
      pw.Text(t,
          style: pw.TextStyle(font: b, fontSize: 8, color: c, letterSpacing: 1.5));

  static pw.Widget _t1MainHead(String t, pw.Font b, PdfColor c) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(children: [
          pw.Container(width: 4, height: 16, color: c),
          pw.SizedBox(width: 8),
          pw.Text(t, style: pw.TextStyle(font: b, fontSize: 12, color: c)),
        ]),
        pw.SizedBox(height: 3),
        pw.Divider(color: PdfColors.grey300, height: 1),
        pw.SizedBox(height: 4),
      ]);

  // ══════════════════════════════════════════════════════════════════════════
  // Template 2 — Minimalistisch
  // Full-width, single column, orange accent, photo top-right
  // ══════════════════════════════════════════════════════════════════════════

  static Future<Uint8List> _template2(
      CvData d, pw.Font f, pw.Font b, pw.Font m) async {
    const accent  = PdfColor.fromInt(0xFFE8904A);
    const dark    = PdfColors.grey900;
    const grey500 = PdfColors.grey600;

    final photo = _photo(d.photoPath);
    final doc   = pw.Document();

    doc.addPage(pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.fromLTRB(40, 36, 40, 36),
      build: (ctx) => [
        // ── Name + photo header ─────────────────────────────────────────────
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(d.name,
                      style: pw.TextStyle(font: b, fontSize: 26, color: dark)),
                  if (d.jobTitle.isNotEmpty) ...[
                    pw.SizedBox(height: 3),
                    pw.Text(d.jobTitle,
                        style: pw.TextStyle(font: m, fontSize: 13, color: accent)),
                  ],
                  pw.SizedBox(height: 8),
                  // Contact inline
                  pw.Wrap(
                    spacing: 14,
                    children: [
                      if (d.email.isNotEmpty)
                        pw.Text(d.email, style: pw.TextStyle(font: f, fontSize: 9, color: grey500)),
                      if (d.phone.isNotEmpty)
                        pw.Text(d.phone, style: pw.TextStyle(font: f, fontSize: 9, color: grey500)),
                      if (d.city.isNotEmpty)
                        pw.Text('${d.city}, ${d.country}',
                            style: pw.TextStyle(font: f, fontSize: 9, color: grey500)),
                      if (d.birthDate.isNotEmpty)
                        pw.Text('Geb. ${d.birthDate}',
                            style: pw.TextStyle(font: f, fontSize: 9, color: grey500)),
                    ],
                  ),
                ],
              ),
            ),
            if (photo != null) ...[
              pw.SizedBox(width: 16),
              pw.Container(
                width: 74, height: 74,
                decoration: pw.BoxDecoration(
                  shape: pw.BoxShape.circle,
                  border: pw.Border.all(color: accent, width: 2.5),
                ),
                child: pw.ClipOval(
                    child: pw.Image(photo,
                        fit: pw.BoxFit.cover, width: 74, height: 74)),
              ),
            ],
          ],
        ),
        pw.SizedBox(height: 6),
        pw.Divider(color: accent, thickness: 2.5, height: 4),
        pw.SizedBox(height: 14),

        // ── Profil ──────────────────────────────────────────────────────────
        if (d.profile.isNotEmpty) ...[
          _t2Head('Profil', b, accent),
          pw.SizedBox(height: 6),
          pw.Text(d.profile,
              style: pw.TextStyle(font: f, fontSize: 9.5, color: PdfColors.grey800, lineSpacing: 2)),
          pw.SizedBox(height: 14),
        ],

        // ── Berufserfahrung ─────────────────────────────────────────────────
        if (d.experience.isNotEmpty) ...[
          _t2Head('Berufserfahrung', b, accent),
          pw.SizedBox(height: 6),
          ...d.experience.map((e) => _expBlock(e, f, b, m, accent)),
        ],

        // ── Ausbildung ──────────────────────────────────────────────────────
        if (d.education.isNotEmpty) ...[
          _t2Head('Ausbildung', b, accent),
          pw.SizedBox(height: 6),
          ...d.education.map((e) => _eduBlock(e, f, b, m, accent)),
        ],

        // ── Bottom row: Fähigkeiten | Sprachen | Zertifikate ────────────────
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            if (d.skills.isNotEmpty)
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _t2Head('Fähigkeiten', b, accent),
                    pw.SizedBox(height: 6),
                    ...d.skills.where((s) => s.isNotEmpty).map(
                          (s) => _bullet0(s, f, accent),
                        ),
                  ],
                ),
              ),
            if (d.languages.isNotEmpty) ...[
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _t2Head('Sprachen', b, accent),
                    pw.SizedBox(height: 6),
                    ...d.languages.map((l) => _langRow0(l, f, b, accent)),
                  ],
                ),
              ),
            ],
            if (d.certificates.isNotEmpty) ...[
              pw.SizedBox(width: 16),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    _t2Head('Zertifikate', b, accent),
                    pw.SizedBox(height: 6),
                    ...d.certificates.where((c) => c.isNotEmpty).map(
                          (c) => _bullet0(c, f, accent),
                        ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    ));
    return doc.save();
  }

  static pw.Widget _t2Head(String t, pw.Font b, PdfColor c) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(t.toUpperCase(),
            style: pw.TextStyle(font: b, fontSize: 9.5, color: c, letterSpacing: 1.5)),
        pw.SizedBox(height: 2),
        pw.Divider(color: PdfColors.grey300, thickness: 0.8, height: 1),
        pw.SizedBox(height: 3),
      ]);

  // ══════════════════════════════════════════════════════════════════════════
  // Template 3 — Kreativ Türkis
  // Teal sidebar (left) with circular photo, white main area
  // ══════════════════════════════════════════════════════════════════════════

  static Future<Uint8List> _template3(
      CvData d, pw.Font f, pw.Font b, pw.Font m) async {
    const side    = PdfColor.fromInt(0xFF0D9488);
    const accent  = PdfColor.fromInt(0xFF14B8A6);
    const dark    = PdfColors.grey900;
    const white   = PdfColors.white;

    final photo = _photo(d.photoPath);
    final doc   = pw.Document();

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          // ── Teal sidebar ─────────────────────────────────────────────────
          pw.Container(
            width: 155,
            color: side,
            padding: const pw.EdgeInsets.all(16),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.SizedBox(height: 6),
                // Circular photo
                pw.Container(
                  width: 80, height: 80,
                  decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    color: accent,
                    border: pw.Border.all(color: white, width: 3),
                  ),
                  child: photo != null
                      ? pw.ClipOval(
                          child: pw.Image(photo,
                              fit: pw.BoxFit.cover, width: 80, height: 80))
                      : pw.Center(
                          child: pw.Text(
                            d.name.isNotEmpty ? d.name[0].toUpperCase() : '?',
                            style: pw.TextStyle(
                                font: b, fontSize: 28, color: white),
                          ),
                        ),
                ),
                pw.SizedBox(height: 12),
                pw.Text(d.name,
                    textAlign: pw.TextAlign.center,
                    style: pw.TextStyle(font: b, fontSize: 13, color: white)),
                if (d.jobTitle.isNotEmpty) ...[
                  pw.SizedBox(height: 3),
                  pw.Text(d.jobTitle,
                      textAlign: pw.TextAlign.center,
                      style: pw.TextStyle(
                          font: f, fontSize: 9, color: _w70)),
                ],
                pw.SizedBox(height: 14),
                pw.Divider(color: _w30, thickness: 0.8, height: 1),
                pw.SizedBox(height: 14),

                // Kontakt
                _t3SideHead('Kontakt', b),
                pw.SizedBox(height: 6),
                if (d.email.isNotEmpty) _sideText(d.email, f, _w80),
                if (d.phone.isNotEmpty) _sideText(d.phone, f, _w80),
                if (d.city.isNotEmpty)
                  _sideText('${d.city}, ${d.country}', f, _w80),
                if (d.birthDate.isNotEmpty)
                  _sideText('Geb. ${d.birthDate}', f, _w80),
                pw.SizedBox(height: 14),

                if (d.skills.isNotEmpty) ...[
                  _t3SideHead('Fähigkeiten', b),
                  pw.SizedBox(height: 6),
                  ...d.skills.where((s) => s.isNotEmpty).map(
                        (s) => pw.Padding(
                          padding: const pw.EdgeInsets.only(bottom: 4),
                          child: pw.Row(children: [
                            pw.Container(
                                width: 5, height: 5,
                                decoration: pw.BoxDecoration(
                                    color: white, shape: pw.BoxShape.circle)),
                            pw.SizedBox(width: 7),
                            pw.Flexible(
                              child: pw.Text(s,
                                  style: pw.TextStyle(
                                      font: f, fontSize: 9, color: _w80)),
                            ),
                          ]),
                        ),
                      ),
                  pw.SizedBox(height: 14),
                ],

                if (d.languages.isNotEmpty) ...[
                  _t3SideHead('Sprachen', b),
                  pw.SizedBox(height: 6),
                  ...d.languages.map((l) => pw.Padding(
                    padding: const pw.EdgeInsets.only(bottom: 5),
                    child: pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text('${l.language}  ${l.level}',
                            style: pw.TextStyle(
                                font: f, fontSize: 9, color: _w80)),
                      ],
                    ),
                  )),
                ],
              ],
            ),
          ),

          // ── White main area ──────────────────────────────────────────────
          pw.Expanded(
            child: pw.Padding(
              padding: const pw.EdgeInsets.fromLTRB(18, 18, 16, 16),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  if (d.profile.isNotEmpty) ...[
                    _t3MainHead('Profil', b, side),
                    pw.SizedBox(height: 6),
                    pw.Text(d.profile,
                        style: pw.TextStyle(font: f, fontSize: 9.5, color: dark, lineSpacing: 2)),
                    pw.SizedBox(height: 14),
                  ],
                  if (d.experience.isNotEmpty) ...[
                    _t3MainHead('Berufserfahrung', b, side),
                    pw.SizedBox(height: 6),
                    ...d.experience.map((e) => _expBlock(e, f, b, m, side)),
                  ],
                  if (d.education.isNotEmpty) ...[
                    _t3MainHead('Ausbildung', b, side),
                    pw.SizedBox(height: 6),
                    ...d.education.map((e) => _eduBlock(e, f, b, m, side)),
                  ],
                  if (d.certificates.isNotEmpty) ...[
                    _t3MainHead('Zertifikate', b, side),
                    pw.SizedBox(height: 6),
                    ...d.certificates.where((c) => c.isNotEmpty).map(
                          (c) => _bullet0(c, f, side),
                        ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    ));
    return doc.save();
  }

  static pw.Widget _t3SideHead(String t, pw.Font b) =>
      pw.Text(t.toUpperCase(),
          style: pw.TextStyle(
              font: b, fontSize: 8, color: PdfColors.white, letterSpacing: 1.5));

  static pw.Widget _t3MainHead(String t, pw.Font b, PdfColor c) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(t, style: pw.TextStyle(font: b, fontSize: 12, color: c)),
        pw.SizedBox(height: 3),
        pw.Container(height: 2, width: 40, color: c),
        pw.SizedBox(height: 6),
      ]);

  // ══════════════════════════════════════════════════════════════════════════
  // Template 4 — Executive Premium
  // Dark header bar, gold accents, two-column content below
  // ══════════════════════════════════════════════════════════════════════════

  static Future<Uint8List> _template4(
      CvData d, pw.Font f, pw.Font b, pw.Font m) async {
    const headerBg = PdfColor.fromInt(0xFF111827);
    const gold     = PdfColor.fromInt(0xFFD97706);
    const leftBg   = PdfColor.fromInt(0xFFF9FAFB);
    const dark     = PdfColors.grey900;
    const grey600  = PdfColors.grey600;

    final photo = _photo(d.photoPath);
    final doc   = pw.Document();

    doc.addPage(pw.Page(
      pageFormat: PdfPageFormat.a4,
      margin: pw.EdgeInsets.zero,
      build: (ctx) => pw.Column(children: [
        // ── Dark header bar ──────────────────────────────────────────────────
        pw.Container(
          color: headerBg,
          padding: const pw.EdgeInsets.fromLTRB(24, 20, 24, 20),
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              if (photo != null) ...[
                pw.Container(
                  width: 62, height: 62,
                  decoration: pw.BoxDecoration(
                    shape: pw.BoxShape.circle,
                    border: pw.Border.all(color: gold, width: 2.5),
                  ),
                  child: pw.ClipOval(
                      child: pw.Image(photo,
                          fit: pw.BoxFit.cover, width: 62, height: 62)),
                ),
                pw.SizedBox(width: 16),
              ],
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(d.name,
                        style: pw.TextStyle(
                            font: b, fontSize: 20, color: PdfColors.white)),
                    if (d.jobTitle.isNotEmpty) ...[
                      pw.SizedBox(height: 3),
                      pw.Text(d.jobTitle,
                          style: pw.TextStyle(font: f, fontSize: 11, color: gold)),
                    ],
                  ],
                ),
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  if (d.email.isNotEmpty) _iconText('✉', d.email, f, 9, _w60),
                  if (d.phone.isNotEmpty) _iconText('✆', d.phone, f, 9, _w60),
                  if (d.city.isNotEmpty)
                    _iconText('⌂', '${d.city}, ${d.country}', f, 9, _w60),
                ],
              ),
            ],
          ),
        ),

        // ── Gold accent line ─────────────────────────────────────────────────
        pw.Container(height: 3, color: gold),

        // ── Body: left info panel + right main ───────────────────────────────
        pw.Expanded(
          child: pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              // Left panel
              pw.Container(
                width: 155,
                color: leftBg,
                padding: const pw.EdgeInsets.all(14),
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    if (d.birthDate.isNotEmpty) ...[
                      _t4Head('Persönliche Daten', b, gold),
                      pw.SizedBox(height: 5),
                      _sideText('Geb. ${d.birthDate}', f, grey600),
                      pw.SizedBox(height: 12),
                    ],
                    if (d.address.isNotEmpty) ...[
                      _t4Head('Adresse', b, gold),
                      pw.SizedBox(height: 5),
                      _sideText(d.address, f, grey600),
                      _sideText('${d.city}, ${d.country}', f, grey600),
                      pw.SizedBox(height: 12),
                    ],
                    if (d.skills.isNotEmpty) ...[
                      _t4Head('Fähigkeiten', b, gold),
                      pw.SizedBox(height: 5),
                      ...d.skills.where((s) => s.isNotEmpty).map(
                            (s) => pw.Padding(
                              padding: const pw.EdgeInsets.only(bottom: 3),
                              child: pw.Row(children: [
                                pw.Container(
                                    width: 4, height: 4,
                                    decoration: pw.BoxDecoration(
                                        color: gold, shape: pw.BoxShape.circle)),
                                pw.SizedBox(width: 6),
                                pw.Flexible(
                                  child: pw.Text(s,
                                      style: pw.TextStyle(
                                          font: f, fontSize: 9.5, color: grey600)),
                                ),
                              ]),
                            ),
                          ),
                      pw.SizedBox(height: 12),
                    ],
                    if (d.languages.isNotEmpty) ...[
                      _t4Head('Sprachen', b, gold),
                      pw.SizedBox(height: 5),
                      ...d.languages.map((l) => pw.Padding(
                        padding: const pw.EdgeInsets.only(bottom: 4),
                        child: pw.Column(
                          crossAxisAlignment: pw.CrossAxisAlignment.start,
                          children: [
                            pw.Text(l.language,
                                style: pw.TextStyle(
                                    font: b, fontSize: 9.5, color: dark)),
                            pw.Text(l.level,
                                style: pw.TextStyle(
                                    font: f, fontSize: 8.5, color: gold)),
                          ],
                        ),
                      )),
                    ],
                    if (d.certificates.isNotEmpty) ...[
                      pw.SizedBox(height: 12),
                      _t4Head('Zertifikate', b, gold),
                      pw.SizedBox(height: 5),
                      ...d.certificates.where((c) => c.isNotEmpty).map(
                            (c) => pw.Padding(
                              padding: const pw.EdgeInsets.only(bottom: 3),
                              child: pw.Text(c,
                                  style: pw.TextStyle(
                                      font: f, fontSize: 9, color: grey600)),
                            ),
                          ),
                    ],
                  ],
                ),
              ),

              // Right main
              pw.Expanded(
                child: pw.Padding(
                  padding: const pw.EdgeInsets.fromLTRB(16, 14, 16, 12),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      if (d.profile.isNotEmpty) ...[
                        _t4MainHead('Profil', b, gold),
                        pw.SizedBox(height: 6),
                        pw.Text(d.profile,
                            style: pw.TextStyle(
                                font: f, fontSize: 9.5, color: dark, lineSpacing: 2)),
                        pw.SizedBox(height: 14),
                      ],
                      if (d.experience.isNotEmpty) ...[
                        _t4MainHead('Berufserfahrung', b, gold),
                        pw.SizedBox(height: 6),
                        ...d.experience.map((e) => _expBlock(e, f, b, m, gold)),
                      ],
                      if (d.education.isNotEmpty) ...[
                        _t4MainHead('Ausbildung', b, gold),
                        pw.SizedBox(height: 6),
                        ...d.education.map((e) => _eduBlock(e, f, b, m, gold)),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ]),
    ));
    return doc.save();
  }

  static pw.Widget _t4Head(String t, pw.Font b, PdfColor c) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Text(t.toUpperCase(),
            style: pw.TextStyle(font: b, fontSize: 8, color: c, letterSpacing: 1.2)),
        pw.SizedBox(height: 2),
        pw.Container(height: 1, color: c),
        pw.SizedBox(height: 4),
      ]);

  static pw.Widget _t4MainHead(String t, pw.Font b, PdfColor c) =>
      pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(children: [
          pw.Container(width: 3, height: 14, color: c),
          pw.SizedBox(width: 8),
          pw.Text(t, style: pw.TextStyle(font: b, fontSize: 12, color: PdfColors.grey900)),
        ]),
        pw.SizedBox(height: 3),
        pw.Divider(color: PdfColors.grey200, thickness: 0.8, height: 1),
        pw.SizedBox(height: 6),
      ]);

  // ══════════════════════════════════════════════════════════════════════════
  // Shared helpers
  // ══════════════════════════════════════════════════════════════════════════

  static pw.Widget _expBlock(
      WorkExperience e, pw.Font f, pw.Font b, pw.Font m, PdfColor accent) {
    final dateRange = e.isCurrent
        ? '${e.startDate} – heute'
        : (e.endDate.isNotEmpty ? '${e.startDate} – ${e.endDate}' : e.startDate);
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(e.position,
                style: pw.TextStyle(font: b, fontSize: 10.5, color: PdfColors.grey900)),
            pw.Text(dateRange,
                style: pw.TextStyle(font: f, fontSize: 8.5, color: accent)),
          ],
        ),
        pw.Text(e.company,
            style: pw.TextStyle(font: m, fontSize: 9.5, color: PdfColors.grey700)),
        if (e.description.isNotEmpty) ...[
          pw.SizedBox(height: 3),
          pw.Text(e.description,
              style: pw.TextStyle(
                  font: f, fontSize: 9, color: PdfColors.grey700, lineSpacing: 1.5)),
        ],
      ]),
    );
  }

  static pw.Widget _eduBlock(
      Education e, pw.Font f, pw.Font b, pw.Font m, PdfColor accent) {
    final dateRange = e.isCurrent
        ? '${e.startDate} – heute'
        : (e.endDate.isNotEmpty ? '${e.startDate} – ${e.endDate}' : e.startDate);
    final subtitle = [e.degree, e.field].where((s) => s.isNotEmpty).join(' – ');
    return pw.Padding(
      padding: const pw.EdgeInsets.only(bottom: 10),
      child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(e.institution,
                style: pw.TextStyle(font: b, fontSize: 10.5, color: PdfColors.grey900)),
            pw.Text(dateRange,
                style: pw.TextStyle(font: f, fontSize: 8.5, color: accent)),
          ],
        ),
        if (subtitle.isNotEmpty)
          pw.Text(subtitle,
              style: pw.TextStyle(font: m, fontSize: 9.5, color: PdfColors.grey700)),
      ]),
    );
  }

  static pw.Widget _sideText(String t, pw.Font f, PdfColor c) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Text(t, style: pw.TextStyle(font: f, fontSize: 9, color: c)),
      );

  static pw.Widget _iconText(
      String icon, String text, pw.Font f, double size, PdfColor c) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 3),
        child: pw.Row(children: [
          pw.Text('$icon  ', style: pw.TextStyle(font: f, fontSize: size, color: c)),
          pw.Text(text, style: pw.TextStyle(font: f, fontSize: size, color: c)),
        ]),
      );

  static pw.Widget _bullet0(String text, pw.Font f, PdfColor c) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 3.5),
            child: pw.Container(
                width: 4, height: 4,
                decoration: pw.BoxDecoration(color: c, shape: pw.BoxShape.circle)),
          ),
          pw.SizedBox(width: 6),
          pw.Flexible(
            child: pw.Text(text,
                style: pw.TextStyle(font: f, fontSize: 9.5, color: PdfColors.grey800)),
          ),
        ]),
      );

  static pw.Widget _bullet1(String text, pw.Font f, PdfColor c) => pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 4),
        child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 3.5),
            child: pw.Container(
                width: 4, height: 4,
                decoration: pw.BoxDecoration(color: c, shape: pw.BoxShape.circle)),
          ),
          pw.SizedBox(width: 6),
          pw.Flexible(
            child: pw.Text(text,
                style: pw.TextStyle(font: f, fontSize: 9, color: _w70)),
          ),
        ]),
      );

  static pw.Widget _langRow0(
      LanguageEntry l, pw.Font f, pw.Font b, PdfColor c) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(l.language,
                style: pw.TextStyle(font: f, fontSize: 9.5, color: PdfColors.grey800)),
            pw.Container(
              padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: pw.BoxDecoration(
                color: c,
                borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
              ),
              child: pw.Text(l.level,
                  style: pw.TextStyle(font: b, fontSize: 8, color: PdfColors.white)),
            ),
          ],
        ),
      );

  static pw.Widget _langRow1(
      LanguageEntry l, pw.Font f, pw.Font b, PdfColor c) =>
      pw.Padding(
        padding: const pw.EdgeInsets.only(bottom: 5),
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text(l.language,
              style: pw.TextStyle(font: b, fontSize: 9, color: PdfColors.white)),
          pw.Text(l.level,
              style: pw.TextStyle(font: f, fontSize: 8, color: c)),
        ]),
      );
}
