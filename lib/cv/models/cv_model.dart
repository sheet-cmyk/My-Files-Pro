import 'dart:math';

// ── Helper ────────────────────────────────────────────────────────────────────
String _uid() =>
    '${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(9999)}';

// ── Work Experience ───────────────────────────────────────────────────────────
class WorkExperience {
  final String id;
  String position;
  String company;
  String startDate;
  String endDate;
  bool isCurrent;
  String description;

  WorkExperience({
    String? id,
    this.position = '',
    this.company = '',
    this.startDate = '',
    this.endDate = '',
    this.isCurrent = false,
    this.description = '',
  }) : id = id ?? _uid();
}

// ── Education ─────────────────────────────────────────────────────────────────
class Education {
  final String id;
  String institution;
  String degree;
  String field;
  String startDate;
  String endDate;
  bool isCurrent;

  Education({
    String? id,
    this.institution = '',
    this.degree = '',
    this.field = '',
    this.startDate = '',
    this.endDate = '',
    this.isCurrent = false,
  }) : id = id ?? _uid();
}

// ── Language Entry ────────────────────────────────────────────────────────────
class LanguageEntry {
  final String id;
  String language;
  String level;

  static const levels = ['A1', 'A2', 'B1', 'B2', 'C1', 'C2', 'Muttersprache'];

  LanguageEntry({
    String? id,
    this.language = '',
    this.level = 'B2',
  }) : id = id ?? _uid();
}

// ── CV Template Metadata ──────────────────────────────────────────────────────
class CvTemplateInfo {
  final String nameAr;
  final String nameEn;
  final String descriptionAr;
  final int primaryColor;
  final int accentColor;
  final int sidebarColor;

  const CvTemplateInfo({
    required this.nameAr,
    required this.nameEn,
    required this.descriptionAr,
    required this.primaryColor,
    required this.accentColor,
    required this.sidebarColor,
  });
}

const kCvTemplates = [
  CvTemplateInfo(
    nameAr: 'كلاسيك أزرق',
    nameEn: 'Klassisch Blau',
    descriptionAr: 'تصميم كلاسيكي احترافي بشريط جانبي أزرق',
    primaryColor: 0xFF1B3A6B,
    accentColor: 0xFF2563EB,
    sidebarColor: 0xFFEEF2FF,
  ),
  CvTemplateInfo(
    nameAr: 'مودرن داكن',
    nameEn: 'Modern Dunkel',
    descriptionAr: 'شريط جانبي داكن أنيق مع لمسات بنفسجية',
    primaryColor: 0xFF1E293B,
    accentColor: 0xFF7C3AED,
    sidebarColor: 0xFF0F172A,
  ),
  CvTemplateInfo(
    nameAr: 'مينيمال',
    nameEn: 'Minimalistisch',
    descriptionAr: 'تصميم نظيف وبسيط بلمسة برتقالية',
    primaryColor: 0xFF111827,
    accentColor: 0xFFE8904A,
    sidebarColor: 0xFFF9FAFB,
  ),
  CvTemplateInfo(
    nameAr: 'كريتيف تيل',
    nameEn: 'Kreativ Türkis',
    descriptionAr: 'شريط تيل إبداعي مع صورة دائرية',
    primaryColor: 0xFF0D9488,
    accentColor: 0xFF14B8A6,
    sidebarColor: 0xFF0D9488,
  ),
  CvTemplateInfo(
    nameAr: 'إكزيكيوتف',
    nameEn: 'Executive Premium',
    descriptionAr: 'تصميم فاخر بلكنات ذهبية احترافية',
    primaryColor: 0xFF111827,
    accentColor: 0xFFD97706,
    sidebarColor: 0xFF1F2937,
  ),
];

// ── CV Data Model ─────────────────────────────────────────────────────────────
class CvData {
  // Persönliche Daten
  String name;
  String jobTitle;
  String email;
  String phone;
  String address;
  String city;
  String country;
  String birthDate;
  String? photoPath;

  // Profil
  String profile;

  // Berufserfahrung
  List<WorkExperience> experience;

  // Ausbildung
  List<Education> education;

  // Fähigkeiten
  List<String> skills;

  // Sprachen
  List<LanguageEntry> languages;

  // Zertifikate
  List<String> certificates;

  // Template selection
  int templateIndex;

  CvData({
    this.name = '',
    this.jobTitle = '',
    this.email = '',
    this.phone = '',
    this.address = '',
    this.city = '',
    this.country = 'Deutschland',
    this.birthDate = '',
    this.photoPath,
    this.profile = '',
    List<WorkExperience>? experience,
    List<Education>? education,
    List<String>? skills,
    List<LanguageEntry>? languages,
    List<String>? certificates,
    this.templateIndex = 0,
  })  : experience = experience ?? [],
        education = education ?? [],
        skills = skills ?? [],
        languages = languages ?? [],
        certificates = certificates ?? [];

  CvData copyWith({
    String? name,
    String? jobTitle,
    String? email,
    String? phone,
    String? address,
    String? city,
    String? country,
    String? birthDate,
    String? photoPath,
    bool clearPhoto = false,
    String? profile,
    List<WorkExperience>? experience,
    List<Education>? education,
    List<String>? skills,
    List<LanguageEntry>? languages,
    List<String>? certificates,
    int? templateIndex,
  }) =>
      CvData(
        name: name ?? this.name,
        jobTitle: jobTitle ?? this.jobTitle,
        email: email ?? this.email,
        phone: phone ?? this.phone,
        address: address ?? this.address,
        city: city ?? this.city,
        country: country ?? this.country,
        birthDate: birthDate ?? this.birthDate,
        photoPath: clearPhoto ? null : (photoPath ?? this.photoPath),
        profile: profile ?? this.profile,
        experience: experience ?? this.experience,
        education: education ?? this.education,
        skills: skills ?? this.skills,
        languages: languages ?? this.languages,
        certificates: certificates ?? this.certificates,
        templateIndex: templateIndex ?? this.templateIndex,
      );
}
