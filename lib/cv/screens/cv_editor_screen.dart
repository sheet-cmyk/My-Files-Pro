import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_form_builder/flutter_form_builder.dart';
import 'package:form_builder_validators/form_builder_validators.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../models/cv_model.dart';
import '../providers/cv_provider.dart';
import 'cv_preview_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────

class CvEditorScreen extends StatefulWidget {
  const CvEditorScreen({super.key});

  @override
  State<CvEditorScreen> createState() => _CvEditorScreenState();
}

class _CvEditorScreenState extends State<CvEditorScreen> {
  final _formKey = GlobalKey<FormBuilderState>();

  // Controllers for dynamic-list fields (experience, education, etc.)
  // are managed directly on the model objects via TextEditingController maps.
  final Map<String, TextEditingController> _expPos  = {};
  final Map<String, TextEditingController> _expComp = {};
  final Map<String, TextEditingController> _expDate = {};
  final Map<String, TextEditingController> _expEnd  = {};
  final Map<String, TextEditingController> _expDesc = {};
  final Map<String, TextEditingController> _eduInst = {};
  final Map<String, TextEditingController> _eduDeg  = {};
  final Map<String, TextEditingController> _eduField= {};
  final Map<String, TextEditingController> _eduDate = {};
  final Map<String, TextEditingController> _eduEnd  = {};
  final Map<String, TextEditingController> _langName= {};
  final Map<String, TextEditingController> _certCtrl= {};
  final TextEditingController _skillInput = TextEditingController();

  // ── Lifecycle ─────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    // Pre-seed controllers from existing provider data (e.g., if returning)
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncControllers());
  }

  void _syncControllers() {
    final cv = context.read<CvProvider>().data;
    for (final e in cv.experience) _ensureExpCtrl(e);
    for (final e in cv.education)  _ensureEduCtrl(e);
    for (final l in cv.languages)  _ensureLangCtrl(l);
    _syncCerts(cv.certificates);
    setState(() {});
  }

  void _ensureExpCtrl(WorkExperience e) {
    _expPos [e.id] ??= TextEditingController(text: e.position);
    _expComp[e.id] ??= TextEditingController(text: e.company);
    _expDate[e.id] ??= TextEditingController(text: e.startDate);
    _expEnd [e.id] ??= TextEditingController(text: e.endDate);
    _expDesc[e.id] ??= TextEditingController(text: e.description);
  }

  void _ensureEduCtrl(Education e) {
    _eduInst [e.id] ??= TextEditingController(text: e.institution);
    _eduDeg  [e.id] ??= TextEditingController(text: e.degree);
    _eduField[e.id] ??= TextEditingController(text: e.field);
    _eduDate [e.id] ??= TextEditingController(text: e.startDate);
    _eduEnd  [e.id] ??= TextEditingController(text: e.endDate);
  }

  void _ensureLangCtrl(LanguageEntry l) {
    _langName[l.id] ??= TextEditingController(text: l.language);
  }

  void _syncCerts(List<String> certs) {
    for (var i = 0; i < certs.length; i++) {
      final key = 'cert_$i';
      _certCtrl[key] ??= TextEditingController(text: certs[i]);
    }
  }

  @override
  void dispose() {
    _skillInput.dispose();
    for (final c in [
      ..._expPos.values, ..._expComp.values, ..._expDate.values,
      ..._expEnd.values, ..._expDesc.values, ..._eduInst.values,
      ..._eduDeg.values, ..._eduField.values, ..._eduDate.values,
      ..._eduEnd.values, ..._langName.values, ..._certCtrl.values,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Save & Navigate ───────────────────────────────────────────────────────

  void _goToPreview() {
    if (!(_formKey.currentState?.saveAndValidate() ?? false)) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('يرجى تعبئة الحقول المطلوبة', style: GoogleFonts.cairo()),
        backgroundColor: Colors.red,
      ));
      return;
    }
    final vals = _formKey.currentState!.value;
    final prov = context.read<CvProvider>();
    final cv   = prov.data;

    // Flush dynamic-list controller values into model objects
    for (final e in cv.experience) {
      e.position    = _expPos [e.id]?.text ?? '';
      e.company     = _expComp[e.id]?.text ?? '';
      e.startDate   = _expDate[e.id]?.text ?? '';
      e.endDate     = _expEnd [e.id]?.text ?? '';
      e.description = _expDesc[e.id]?.text ?? '';
    }
    for (final e in cv.education) {
      e.institution = _eduInst [e.id]?.text ?? '';
      e.degree      = _eduDeg  [e.id]?.text ?? '';
      e.field       = _eduField[e.id]?.text ?? '';
      e.startDate   = _eduDate [e.id]?.text ?? '';
      e.endDate     = _eduEnd  [e.id]?.text ?? '';
    }
    for (final l in cv.languages) {
      l.language = _langName[l.id]?.text ?? '';
    }
    for (var i = 0; i < cv.certificates.length; i++) {
      cv.certificates[i] = _certCtrl['cert_$i']?.text ?? '';
    }

    prov.saveData(cv.copyWith(
      name:       vals['name']     ?? '',
      jobTitle:   vals['jobTitle'] ?? '',
      email:      vals['email']    ?? '',
      phone:      vals['phone']    ?? '',
      address:    vals['address']  ?? '',
      city:       vals['city']     ?? '',
      country:    vals['country']  ?? 'Deutschland',
      birthDate:  vals['birthDate']?? '',
      profile:    vals['profile']  ?? '',
    ));

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider.value(
          value: prov,
          child: const CvPreviewScreen(),
        ),
      ),
    );
  }

  // ── Photo picker ──────────────────────────────────────────────────────────

  Future<void> _pickPhoto() async {
    final choice = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => Directionality(
        textDirection: TextDirection.rtl,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('اختر الصورة الشخصية',
                style: GoogleFonts.cairo(
                    fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: Color(0xFFE8904A)),
              title: Text('كاميرا', style: GoogleFonts.cairo()),
              onTap: () => Navigator.pop(context, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: Color(0xFFE8904A)),
              title: Text('المعرض', style: GoogleFonts.cairo()),
              onTap: () => Navigator.pop(context, ImageSource.gallery),
            ),
          ]),
        ),
      ),
    );
    if (choice == null) return;
    final img = await ImagePicker().pickImage(
        source: choice, imageQuality: 85, maxWidth: 400);
    if (img != null && mounted) {
      context.read<CvProvider>().setPhoto(img.path);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: AppBar(
          backgroundColor: const Color(0xFFE8904A),
          foregroundColor: Colors.white,
          title: Text('تعبئة بيانات السيرة الذاتية',
              style: GoogleFonts.cairo(fontWeight: FontWeight.w800)),
          actions: [
            TextButton.icon(
              onPressed: _goToPreview,
              icon: const Icon(Icons.visibility_rounded,
                  color: Colors.white, size: 18),
              label: Text('معاينة',
                  style: GoogleFonts.cairo(
                      color: Colors.white, fontWeight: FontWeight.w700)),
            ),
          ],
        ),
        body: FormBuilder(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
            children: [
              _sectionCard(
                icon: Icons.person_rounded,
                title: 'Persönliche Daten · البيانات الشخصية',
                color: const Color(0xFF1B3A6B),
                child: _buildPersonalSection(),
              ).animate().fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.person_search_rounded,
                title: 'Profil · الملف الشخصي',
                color: const Color(0xFF7C3AED),
                child: _buildProfileSection(),
              ).animate(delay: 60.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.work_rounded,
                title: 'Berufserfahrung · الخبرة العملية',
                color: const Color(0xFF0D9488),
                child: _buildExperienceSection(),
              ).animate(delay: 120.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.school_rounded,
                title: 'Ausbildung · التعليم',
                color: const Color(0xFF2563EB),
                child: _buildEducationSection(),
              ).animate(delay: 180.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.stars_rounded,
                title: 'Fähigkeiten · المهارات',
                color: const Color(0xFFD97706),
                child: _buildSkillsSection(),
              ).animate(delay: 240.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.translate_rounded,
                title: 'Sprachen · اللغات',
                color: const Color(0xFF059669),
                child: _buildLanguagesSection(),
              ).animate(delay: 300.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.verified_rounded,
                title: 'Zertifikate · الشهادات',
                color: const Color(0xFFE53935),
                child: _buildCertificatesSection(),
              ).animate(delay: 360.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),

              const SizedBox(height: 14),
              _sectionCard(
                icon: Icons.contact_mail_rounded,
                title: 'Kontakt · التواصل',
                color: const Color(0xFF64748B),
                child: _buildContactSection(),
              ).animate(delay: 420.ms).fadeIn(duration: 300.ms).slideY(begin: 0.15, end: 0),
            ],
          ),
        ),

        bottomNavigationBar: Padding(
          padding: EdgeInsets.only(
            left: 16, right: 16,
            bottom: MediaQuery.of(context).padding.bottom + 12,
          ),
          child: FilledButton.icon(
            onPressed: _goToPreview,
            icon: const Icon(Icons.picture_as_pdf_rounded),
            label: Text('معاينة وتصدير PDF',
                style: GoogleFonts.cairo(
                    fontSize: 16, fontWeight: FontWeight.w800)),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE8904A),
              minimumSize: const Size.fromHeight(54),
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            ),
          ),
        ),
      ),
    );
  }

  // ── Section wrapper ───────────────────────────────────────────────────────

  Widget _sectionCard({
    required IconData icon,
    required String title,
    required Color color,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.1),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: true,
          leading: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: color, size: 20),
          ),
          title: Text(title,
              style: GoogleFonts.cairo(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87)),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: child,
            ),
          ],
        ),
      ),
    );
  }

  // ── Persönliche Daten ─────────────────────────────────────────────────────

  Widget _buildPersonalSection() {
    return Consumer<CvProvider>(
      builder: (_, prov, __) {
        final photoPath = prov.data.photoPath;
        return Column(children: [
          // Photo picker
          Center(
            child: GestureDetector(
              onTap: _pickPhoto,
              child: Stack(children: [
                CircleAvatar(
                  radius: 48,
                  backgroundColor: const Color(0xFFE8904A).withValues(alpha: 0.15),
                  backgroundImage: photoPath != null
                      ? FileImage(File(photoPath))
                      : null,
                  child: photoPath == null
                      ? const Icon(Icons.add_a_photo_rounded,
                          size: 32, color: Color(0xFFE8904A))
                      : null,
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 28, height: 28,
                    decoration: const BoxDecoration(
                        color: Color(0xFFE8904A), shape: BoxShape.circle),
                    child: const Icon(Icons.edit_rounded,
                        color: Colors.white, size: 16),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 16),

          _field('name',       'الاسم الكامل',       'z.B. Mohamed Al-Ahmad',
              validator: FormBuilderValidators.required()),
          _field('jobTitle',   'المسمى الوظيفي',     'z.B. Software Engineer'),
          _field('birthDate',  'تاريخ الميلاد',      'z.B. 01.01.1990'),
        ]);
      },
    );
  }

  // ── Profil ────────────────────────────────────────────────────────────────

  Widget _buildProfileSection() => _field(
        'profile',
        'الملف الشخصي (Profil)',
        'اكتب نبذة مختصرة عنك باللغة الألمانية أو العربية...',
        maxLines: 4,
      );

  // ── Berufserfahrung ───────────────────────────────────────────────────────

  Widget _buildExperienceSection() {
    return Consumer<CvProvider>(builder: (_, prov, __) {
      final list = prov.data.experience;
      return Column(children: [
        ...list.asMap().entries.map((entry) {
          final i = entry.key;
          final e = entry.value;
          _ensureExpCtrl(e);
          return _expCard(i, e, prov);
        }),
        const SizedBox(height: 8),
        _addButton('إضافة خبرة عملية', Icons.add_business_rounded,
            const Color(0xFF0D9488), prov.addExperience),
      ]);
    });
  }

  Widget _expCard(int index, WorkExperience e, CvProvider prov) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0D9488).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF0D9488).withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: const Color(0xFF0D9488),
                borderRadius: BorderRadius.circular(6)),
            child: Text('${index + 1}',
                style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 11)),
          ),
          const Spacer(),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () {
              _expPos .remove(e.id);
              _expComp.remove(e.id);
              _expDate.remove(e.id);
              _expEnd .remove(e.id);
              _expDesc.remove(e.id);
              prov.removeExperience(e.id);
            },
            icon: const Icon(Icons.delete_rounded, color: Colors.red, size: 20),
          ),
        ]),
        const SizedBox(height: 10),
        _rawField(_expPos [e.id]!, 'المسمى الوظيفي', 'Position'),
        _rawField(_expComp[e.id]!, 'اسم الشركة / المؤسسة', 'Unternehmen'),
        Row(children: [
          Expanded(child: _rawField(_expDate[e.id]!, 'تاريخ البدء', '01/2022')),
          const SizedBox(width: 8),
          Expanded(
            child: StatefulBuilder(builder: (ctx, ss) {
              return Column(children: [
                _rawField(_expEnd[e.id]!, 'تاريخ الانتهاء', 'heute'),
                Row(children: [
                  Checkbox(
                    value: e.isCurrent,
                    onChanged: (v) { ss(() => e.isCurrent = v ?? false); },
                    activeColor: const Color(0xFF0D9488),
                  ),
                  Text('لا يزال جارياً',
                      style: GoogleFonts.cairo(fontSize: 11, color: Colors.black54)),
                ]),
              ]);
            }),
          ),
        ]),
        _rawField(_expDesc[e.id]!, 'وصف المهام', 'Beschreibung der Tätigkeiten...',
            maxLines: 3),
      ]),
    );
  }

  // ── Ausbildung ────────────────────────────────────────────────────────────

  Widget _buildEducationSection() {
    return Consumer<CvProvider>(builder: (_, prov, __) {
      final list = prov.data.education;
      return Column(children: [
        ...list.asMap().entries.map((entry) {
          final i = entry.key;
          final e = entry.value;
          _ensureEduCtrl(e);
          return _eduCard(i, e, prov);
        }),
        const SizedBox(height: 8),
        _addButton('إضافة شهادة / دراسة', Icons.add_chart_rounded,
            const Color(0xFF2563EB), prov.addEducation),
      ]);
    });
  }

  Widget _eduCard(int index, Education e, CvProvider prov) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF2563EB).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF2563EB).withValues(alpha: 0.25)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
                color: const Color(0xFF2563EB),
                borderRadius: BorderRadius.circular(6)),
            child: Text('${index + 1}',
                style: GoogleFonts.cairo(
                    color: Colors.white, fontWeight: FontWeight.w800, fontSize: 11)),
          ),
          const Spacer(),
          IconButton(
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
            onPressed: () {
              _eduInst.remove(e.id);
              _eduDeg .remove(e.id);
              _eduField.remove(e.id);
              _eduDate.remove(e.id);
              _eduEnd .remove(e.id);
              prov.removeEducation(e.id);
            },
            icon: const Icon(Icons.delete_rounded, color: Colors.red, size: 20),
          ),
        ]),
        const SizedBox(height: 10),
        _rawField(_eduInst [e.id]!, 'اسم المؤسسة التعليمية', 'Hochschule / Schule'),
        _rawField(_eduDeg  [e.id]!, 'الشهادة / الدرجة',       'Abschluss'),
        _rawField(_eduField[e.id]!, 'التخصص',                 'Studiengang / Fachrichtung'),
        Row(children: [
          Expanded(child: _rawField(_eduDate[e.id]!, 'تاريخ البدء', '10/2018')),
          const SizedBox(width: 8),
          Expanded(child: _rawField(_eduEnd [e.id]!, 'تاريخ الانتهاء', '09/2022')),
        ]),
      ]),
    );
  }

  // ── Fähigkeiten ───────────────────────────────────────────────────────────

  Widget _buildSkillsSection() {
    return Consumer<CvProvider>(builder: (_, prov, __) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Chips
        if (prov.data.skills.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: prov.data.skills.asMap().entries.map((entry) {
              return InputChip(
                label: Text(entry.value, style: GoogleFonts.cairo(fontSize: 13)),
                deleteIcon: const Icon(Icons.close, size: 16),
                onDeleted: () => prov.removeSkill(entry.key),
                backgroundColor: const Color(0xFFD97706).withValues(alpha: 0.12),
                deleteIconColor: Colors.red,
                side: BorderSide(
                    color: const Color(0xFFD97706).withValues(alpha: 0.4)),
              );
            }).toList(),
          ),
        const SizedBox(height: 10),
        // Add skill input
        Row(children: [
          Expanded(
            child: TextField(
              controller: _skillInput,
              style: GoogleFonts.cairo(),
              decoration: _inputDeco('أضف مهارة', 'z.B. Python, Excel...'),
              onSubmitted: (_) => _addSkill(prov),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: () => _addSkill(prov),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            ),
            child: const Icon(Icons.add_rounded, color: Colors.white),
          ),
        ]),
      ]);
    });
  }

  void _addSkill(CvProvider prov) {
    prov.addSkill(_skillInput.text);
    _skillInput.clear();
  }

  // ── Sprachen ──────────────────────────────────────────────────────────────

  Widget _buildLanguagesSection() {
    return Consumer<CvProvider>(builder: (_, prov, __) {
      return Column(children: [
        ...prov.data.languages.map((l) {
          _ensureLangCtrl(l);
          return _langCard(l, prov);
        }),
        const SizedBox(height: 8),
        _addButton('إضافة لغة', Icons.add_circle_rounded,
            const Color(0xFF059669), prov.addLanguage),
      ]);
    });
  }

  Widget _langCard(LanguageEntry l, CvProvider prov) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF059669).withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF059669).withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Expanded(
            child: _rawField(_langName[l.id]!, 'اسم اللغة', 'z.B. Arabisch')),
        const SizedBox(width: 10),
        DropdownButton<String>(
          value: l.level,
          underline: const SizedBox(),
          borderRadius: BorderRadius.circular(12),
          items: LanguageEntry.levels
              .map((lv) => DropdownMenuItem(
                    value: lv,
                    child: Text(lv, style: GoogleFonts.cairo(fontSize: 13)),
                  ))
              .toList(),
          onChanged: (v) {
            if (v != null) prov.updateLanguageLevel(l.id, v);
          },
        ),
        const SizedBox(width: 4),
        IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
          onPressed: () {
            _langName.remove(l.id);
            prov.removeLanguage(l.id);
          },
          icon: const Icon(Icons.delete_rounded, color: Colors.red, size: 20),
        ),
      ]),
    );
  }

  // ── Zertifikate ───────────────────────────────────────────────────────────

  Widget _buildCertificatesSection() {
    return Consumer<CvProvider>(builder: (_, prov, __) {
      return Column(children: [
        ...prov.data.certificates.asMap().entries.map((entry) {
          final key = 'cert_${entry.key}';
          _certCtrl[key] ??= TextEditingController(text: entry.value);
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            child: Row(children: [
              Expanded(
                  child: _rawField(
                      _certCtrl[key]!, 'اسم الشهادة', 'z.B. IELTS, AWS...')),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () {
                  _certCtrl.remove(key);
                  prov.removeCertificate(entry.key);
                },
                icon: const Icon(Icons.delete_rounded, color: Colors.red, size: 20),
              ),
            ]),
          );
        }),
        const SizedBox(height: 8),
        _addButton('إضافة شهادة', Icons.verified_rounded,
            const Color(0xFFE53935), prov.addCertificate),
      ]);
    });
  }

  // ── Kontakt ───────────────────────────────────────────────────────────────

  Widget _buildContactSection() => Column(children: [
        _field('email',   'البريد الإلكتروني', 'name@email.com',
            validator: FormBuilderValidators.email()),
        _field('phone',   'رقم الهاتف',         '+49 xxx xxx xxxx'),
        _field('address', 'العنوان',             'Straße und Hausnummer'),
        _field('city',    'المدينة',             'z.B. Berlin'),
        _field('country', 'الدولة',              'Deutschland'),
      ]);

  // ── Field helpers ─────────────────────────────────────────────────────────

  Widget _field(
    String name,
    String label,
    String hint, {
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: FormBuilderTextField(
        name: name,
        maxLines: maxLines,
        style: GoogleFonts.cairo(fontSize: 14),
        decoration: _inputDeco(label, hint),
        validator: validator,
      ),
    );
  }

  Widget _rawField(
    TextEditingController ctrl,
    String label,
    String hint, {
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        controller: ctrl,
        maxLines: maxLines,
        style: GoogleFonts.cairo(fontSize: 13),
        decoration: _inputDeco(label, hint),
      ),
    );
  }

  InputDecoration _inputDeco(String label, String hint) => InputDecoration(
        labelText: label,
        hintText: hint,
        labelStyle:
            GoogleFonts.cairo(fontSize: 13, color: Colors.black54),
        hintStyle: GoogleFonts.cairo(fontSize: 12, color: Colors.black26),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide:
              const BorderSide(color: Color(0xFFE8904A), width: 2),
        ),
        isDense: true,
      );

  Widget _addButton(
      String label, IconData icon, Color color, VoidCallback onTap) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18, color: color),
        label: Text(label,
            style: GoogleFonts.cairo(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: color)),
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: color.withValues(alpha: 0.5), width: 1.5),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          padding: const EdgeInsets.symmetric(vertical: 10),
        ),
      ),
    );
  }
}
