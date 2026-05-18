import 'package:flutter/foundation.dart';
import '../models/cv_model.dart';

class CvProvider extends ChangeNotifier {
  CvData _data = CvData();

  CvData get data => _data;
  int get templateIndex => _data.templateIndex;

  // ── Template ──────────────────────────────────────────────────────────────

  void selectTemplate(int index) {
    _data = _data.copyWith(templateIndex: index);
    notifyListeners();
  }

  // ── Bulk save (called from editor before preview) ─────────────────────────

  void saveData(CvData updated) {
    _data = updated;
    notifyListeners();
  }

  // ── Photo ─────────────────────────────────────────────────────────────────

  void setPhoto(String? path) {
    if (path == null) {
      _data = _data.copyWith(clearPhoto: true);
    } else {
      _data = _data.copyWith(photoPath: path);
    }
    notifyListeners();
  }

  // ── Berufserfahrung ───────────────────────────────────────────────────────

  void addExperience() {
    _data.experience.add(WorkExperience());
    notifyListeners();
  }

  void removeExperience(String id) {
    _data.experience.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ── Ausbildung ────────────────────────────────────────────────────────────

  void addEducation() {
    _data.education.add(Education());
    notifyListeners();
  }

  void removeEducation(String id) {
    _data.education.removeWhere((e) => e.id == id);
    notifyListeners();
  }

  // ── Fähigkeiten ───────────────────────────────────────────────────────────

  void addSkill(String skill) {
    if (skill.trim().isNotEmpty) {
      _data.skills.add(skill.trim());
      notifyListeners();
    }
  }

  void removeSkill(int index) {
    if (index >= 0 && index < _data.skills.length) {
      _data.skills.removeAt(index);
      notifyListeners();
    }
  }

  // ── Sprachen ──────────────────────────────────────────────────────────────

  void addLanguage() {
    _data.languages.add(LanguageEntry());
    notifyListeners();
  }

  void removeLanguage(String id) {
    _data.languages.removeWhere((l) => l.id == id);
    notifyListeners();
  }

  void updateLanguageLevel(String id, String level) {
    final l = _data.languages.firstWhere((l) => l.id == id,
        orElse: () => LanguageEntry());
    l.level = level;
    notifyListeners();
  }

  // ── Zertifikate ───────────────────────────────────────────────────────────

  void addCertificate() {
    _data.certificates.add('');
    notifyListeners();
  }

  void removeCertificate(int index) {
    if (index >= 0 && index < _data.certificates.length) {
      _data.certificates.removeAt(index);
      notifyListeners();
    }
  }

  void updateCertificate(int index, String value) {
    if (index >= 0 && index < _data.certificates.length) {
      _data.certificates[index] = value;
    }
  }
}
