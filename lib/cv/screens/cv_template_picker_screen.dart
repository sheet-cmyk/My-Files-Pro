import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../models/cv_model.dart';
import '../providers/cv_provider.dart';
import '../../l10n/strings.dart';
import 'cv_editor_screen.dart';

// ── Entry point (wraps Provider) ──────────────────────────────────────────────

class CvBuilderEntry extends StatelessWidget {
  const CvBuilderEntry({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const CvBuilderEntry()),
      );

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
        create: (_) => CvProvider(),
        child: const CvTemplatePickerScreen(),
      );
}

// ── Template Picker ───────────────────────────────────────────────────────────

class CvTemplatePickerScreen extends StatefulWidget {
  const CvTemplatePickerScreen({super.key});

  @override
  State<CvTemplatePickerScreen> createState() => _CvTemplatePickerScreenState();
}

class _CvTemplatePickerScreenState extends State<CvTemplatePickerScreen>
    with LocaleAware<CvTemplatePickerScreen> {
  int _selected = 0;

  void _proceed() {
    final prov = context.read<CvProvider>();
    prov.selectTemplate(_selected);
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: prov,
          child: const CvEditorScreen(),
        ),
      ),
    );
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
          title: Text(S.chooseTemplate,
              style: GoogleFonts.cairo(fontWeight: FontWeight.w800)),
          centerTitle: true,
          elevation: 0,
        ),
        body: Column(
          children: [
            // Header subtitle
            Container(
              color: const Color(0xFFE8904A),
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              width: double.infinity,
              child: Text(
                S.templatesSubtitle,
                style: GoogleFonts.cairo(
                    color: Colors.white70, fontSize: 13),
                textAlign: TextAlign.center,
              ),
            ),

            // Templates list
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 120),
                itemCount: kCvTemplates.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (_, i) => _TemplateCard(
                  index: i,
                  info: kCvTemplates[i],
                  isSelected: _selected == i,
                  onTap: () => setState(() => _selected = i),
                )
                    .animate(delay: Duration(milliseconds: i * 80))
                    .fadeIn(duration: 350.ms)
                    .slideY(begin: 0.2, end: 0, duration: 350.ms,
                        curve: Curves.easeOutCubic),
              ),
            ),
          ],
        ),

        // Bottom CTA
        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(
            left: 20, right: 20, bottom: MediaQuery.of(context).padding.bottom + 16,
          ),
          child: FilledButton.icon(
            onPressed: _proceed,
            icon: const Icon(Icons.edit_document, size: 20),
            label: Text(S.startFilling,
                style: GoogleFonts.cairo(fontSize: 16, fontWeight: FontWeight.w800)),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE8904A),
              minimumSize: const Size.fromHeight(54),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              elevation: 4,
              shadowColor: const Color(0xFFE8904A).withValues(alpha: 0.5),
            ),
          ),
        ),
      ),
    );
  }
}

// ── Template Card ─────────────────────────────────────────────────────────────

class _TemplateCard extends StatelessWidget {
  final int index;
  final CvTemplateInfo info;
  final bool isSelected;
  final VoidCallback onTap;

  const _TemplateCard({
    required this.index,
    required this.info,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final primary = Color(info.primaryColor);
    final accent  = Color(info.accentColor);
    final sidebar = Color(info.sidebarColor);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? accent : Colors.white.withValues(alpha: 0.5),
            width: isSelected ? 2.5 : 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: isSelected
                  ? accent.withValues(alpha: 0.3)
                  : Colors.black.withValues(alpha: 0.08),
              blurRadius: isSelected ? 16 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // ── Mini CV preview ────────────────────────────────────────────
            ClipRRect(
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(18)),
              child: SizedBox(
                width: 110,
                height: 130,
                child: _buildPreview(index, primary, accent, sidebar),
              ),
            ),

            // ── Info ───────────────────────────────────────────────────────
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text('${index + 1}',
                            style: GoogleFonts.cairo(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: accent)),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(S.isAr ? info.nameAr : info.nameEn,
                            style: GoogleFonts.cairo(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: Colors.black87)),
                      ),
                    ]),
                    const SizedBox(height: 4),
                    if (S.isAr)
                      Text(info.nameEn,
                          style: GoogleFonts.roboto(
                              fontSize: 11, color: Colors.black38)),
                    if (S.isAr) const SizedBox(height: 8),
                    if (S.isAr) Text(info.descriptionAr,
                        style: GoogleFonts.cairo(
                            fontSize: 12, color: Colors.black54, height: 1.4)),
                    const SizedBox(height: 10),
                    if (isSelected)
                      Row(children: [
                        Icon(Icons.check_circle_rounded,
                            color: accent, size: 18),
                        const SizedBox(width: 5),
                        Text(S.selectedLabel,
                            style: GoogleFonts.cairo(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: accent)),
                      ]).animate().scale(
                          begin: const Offset(0.5, 0.5),
                          end: const Offset(1, 1),
                          duration: 200.ms),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Mini preview builders ─────────────────────────────────────────────────

  Widget _buildPreview(
      int i, Color primary, Color accent, Color sidebar) {
    switch (i) {
      case 0: return _preview0(primary, accent, sidebar);
      case 1: return _preview1(primary, accent, sidebar);
      case 2: return _preview2(primary, accent);
      case 3: return _preview3(primary, accent);
      case 4: return _preview4(primary, accent);
      default: return _preview0(primary, accent, sidebar);
    }
  }

  // Template 0 — Classic Blue: navy header + blue sidebar
  Widget _preview0(Color primary, Color accent, Color sidebar) => Column(
        children: [
          Container(
            height: 36,
            color: primary,
            padding: const EdgeInsets.all(6),
            child: Row(children: [
              Container(
                  width: 24, height: 24,
                  decoration: const BoxDecoration(
                      color: Colors.white30, shape: BoxShape.circle)),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(height: 5, width: 55,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(2))),
                      const SizedBox(height: 3),
                      Container(height: 3, width: 35,
                          decoration: BoxDecoration(
                              color: Colors.white38,
                              borderRadius: BorderRadius.circular(2))),
                    ]),
              ),
            ]),
          ),
          Expanded(
            child: Row(children: [
              Container(
                width: 38,
                color: sidebar,
                padding: const EdgeInsets.all(5),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(4, (i) => Container(
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 5),
                      decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2)),
                    ))),
              ),
              Expanded(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(5),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _fakeSection(accent),
                        const SizedBox(height: 6),
                        _fakeSection(accent),
                      ]),
                ),
              ),
            ]),
          ),
        ],
      );

  // Template 1 — Modern Dark: dark sidebar
  Widget _preview1(Color primary, Color accent, Color sidebar) => Row(
        children: [
          Container(
            width: 38,
            color: const Color(0xFF1E293B),
            padding: const EdgeInsets.all(5),
            child: Column(children: [
              Container(
                  width: 28, height: 28,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: accent, width: 1.5))),
              const SizedBox(height: 6),
              ...List.generate(3, (i) => Container(
                height: 3,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                    color: i == 0
                        ? accent
                        : Colors.white24,
                    borderRadius: BorderRadius.circular(2)),
              )),
            ]),
          ),
          Expanded(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(5),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _fakeSection(accent),
                    const SizedBox(height: 6),
                    _fakeSection(accent),
                  ]),
            ),
          ),
        ],
      );

  // Template 2 — Minimalist: clean white + orange
  Widget _preview2(Color primary, Color accent) => Container(
        color: Colors.white,
        padding: const EdgeInsets.all(8),
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(height: 7, width: 60,
                        decoration: BoxDecoration(
                            color: Colors.grey.shade900,
                            borderRadius: BorderRadius.circular(2))),
                    const SizedBox(height: 3),
                    Container(height: 4, width: 40,
                        decoration: BoxDecoration(
                            color: accent,
                            borderRadius: BorderRadius.circular(2))),
                  ]),
                ),
                Container(
                    width: 22, height: 22,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: accent, width: 1.5))),
              ]),
              const SizedBox(height: 5),
              Container(height: 1.5, color: accent),
              const SizedBox(height: 6),
              _fakeSection(accent),
              const SizedBox(height: 4),
              _fakeSection(accent),
            ]),
      );

  // Template 3 — Creative Teal: teal sidebar
  Widget _preview3(Color primary, Color accent) => Row(
        children: [
          Container(
            width: 38,
            color: primary,
            padding: const EdgeInsets.all(5),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                      width: 22, height: 22,
                      decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white54, width: 1.5))),
                  const SizedBox(height: 5),
                  ...List.generate(4, (i) => Container(
                    height: 3,
                    margin: const EdgeInsets.only(bottom: 4),
                    decoration: BoxDecoration(
                        color: Colors.white38,
                        borderRadius: BorderRadius.circular(2)),
                  )),
                ]),
          ),
          Expanded(
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(5),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                _fakeSection(primary),
                const SizedBox(height: 6),
                _fakeSection(primary),
              ]),
            ),
          ),
        ],
      );

  // Template 4 — Executive: dark header + gold
  Widget _preview4(Color primary, Color accent) => Column(
        children: [
          Container(
            height: 34,
            color: primary,
            padding: const EdgeInsets.all(6),
            child: Row(children: [
              Container(
                  width: 22, height: 22,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: accent, width: 1.5))),
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(height: 5, width: 50,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(2))),
                      const SizedBox(height: 3),
                      Container(height: 3, width: 32,
                          decoration: BoxDecoration(
                              color: accent,
                              borderRadius: BorderRadius.circular(2))),
                    ]),
              ),
            ]),
          ),
          Container(height: 2, color: accent),
          Expanded(
            child: Row(children: [
              Container(
                width: 38,
                color: const Color(0xFFF9FAFB),
                padding: const EdgeInsets.all(5),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: List.generate(3, (i) => Container(
                      height: 3,
                      margin: const EdgeInsets.only(bottom: 5),
                      decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.5),
                          borderRadius: BorderRadius.circular(2)),
                    ))),
              ),
              Expanded(
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.all(5),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    _fakeSection(accent),
                    const SizedBox(height: 6),
                    _fakeSection(accent),
                  ]),
                ),
              ),
            ]),
          ),
        ],
      );

  Widget _fakeSection(Color accent) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(height: 4, width: 45,
              decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 3),
          ...List.generate(2, (i) => Container(
            height: 3,
            width: i == 0 ? 70 : 55,
            margin: const EdgeInsets.only(bottom: 3),
            decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2)),
          )),
        ],
      );
}
