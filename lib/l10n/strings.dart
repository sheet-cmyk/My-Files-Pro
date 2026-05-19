import 'package:flutter/material.dart';
import '../services/locale_service.dart';

class S {
  static bool get isAr => LocaleService.notifier.value.languageCode == 'ar';
  static bool get isDe => LocaleService.notifier.value.languageCode == 'de';

  static String _t(String ar, String en, String de) {
    if (isAr) return ar;
    if (isDe) return de;
    return en;
  }

  static TextDirection get textDir =>
      isAr ? TextDirection.rtl : TextDirection.ltr;

  // ── App ──────────────────────────────────────────────────────────────────────
  static String get appName => _t('حافظة ذكية', 'Smart Portfolio', 'Intelligente Mappe');

  // ── Navigation ───────────────────────────────────────────────────────────────
  static String get navHome      => _t('الرئيسية', 'Home',    'Startseite');
  static String get navFiles     => _t('الملفات',  'Files',   'Dateien');
  static String get navCamera    => _t('مسح ضوئي', 'Scanner', 'Scanner');
  static String get navPhoto     => _t('الكاميرا', 'Camera',  'Kamera');
  static String get navFavorites => _t('المفضلة',  'Favorites', 'Favoriten');

  // ── Home Screen ──────────────────────────────────────────────────────────────
  static String get welcome         => _t('مرحبًا بك!',                 'Welcome!',                       'Willkommen!');
  static String get manageFiles     => _t('إدارة ملفاتك بسهولة وأمان', 'Manage files easily and safely', 'Dateien einfach und sicher verwalten');
  static String get cloudStorage    => _t('مخزن السحابة',               'Cloud Storage',                  'Cloud-Speicher');
  static String get offline         => _t('غير متصل',                   'Unavailable',                    'Nicht verfügbar');
  static String get internalStorage => _t('التخزين الداخلي',            'Internal Storage',               'Interner Speicher');
  static String get loading         => _t('جارٍ التحميل...',            'Loading...',                     'Laden...');
  static String get failedRead      => _t('تعذّر القراءة',              'Failed to read',                 'Lesen fehlgeschlagen');
  static String get available       => _t('متاح',                       'available',                      'verfügbar');
  static String get of              => _t('من',                         'of',                             'von');
  static String get alertCard       => _t('تنبيه',                      'Alerts',                         'Benachrichtigung');
  static String get photosDocuments => _t('مستندات وصور',               'Photos & Docs',                  'Fotos & Dokumente');
  static String get imagesToPdf     => _t('تحويل الصور إلى PDF',        'Images to PDF',                  'Bilder zu PDF');
  static String get mergePdf        => _t('دمج ملفات PDF',              'Merge PDF Files',                'PDF-Dateien zusammenführen');
  static String get wordEditor      => _t('تعديل ملفات وورد',           'Edit Word Files',                'Word-Dateien bearbeiten');

  // ── Word Editor ───────────────────────────────────────────────────────────────
  static String get wordEditorTitle       => _t('مستند جديد',           'New Document',          'Neues Dokument');
  static String get wordEditorOpen        => _t('فتح ملف وورد',         'Open Word File',        'Word-Datei öffnen');
  static String get wordEditorSave        => _t('حفظ',                  'Save',                  'Speichern');
  static String get wordEditorSaveAs      => _t('حفظ باسم...',          'Save As...',            'Speichern unter...');
  static String get wordEditorExportPdf   => _t('تصدير PDF',            'Export as PDF',         'Als PDF exportieren');
  static String get wordEditorInsertImg   => _t('إدراج صورة',           'Insert Image',          'Bild einfügen');
  static String get wordEditorSuggest     => _t('اقتراحات ذكية',        'Smart Tips',            'Intelligente Tipps');
  static String get wordEditorFileName    => _t('اسم الملف',            'File Name',             'Dateiname');
  static String get wordEditorPlaceholder => _t('ابدأ الكتابة هنا...', 'Start typing here...', 'Hier tippen...');
  static String get wordEditorWords       => _t('الكلمات',              'Words',                 'Wörter');
  static String get wordEditorSavedOk     => _t('تم الحفظ بنجاح ✓',    'Saved successfully ✓', 'Erfolgreich gespeichert ✓');
  static String get wordEditorNoSuggestions => _t('النص رائع! لا اقتراحات.', 'Looks great! No suggestions.', 'Sieht gut aus! Keine Vorschläge.');
  static String get wordEditorNew         => _t('مستند جديد',           'New Document',          'Neues Dokument');
  static String get wordEditorShare       => _t('مشاركة',               'Share',                 'Teilen');
  static String get imagesUnit            => _t('صورة',                 'images',                'Bilder');
  static String get documentsUnit         => _t('مستند',                'docs',                  'Dokumente');

  // ── Folders Screen ───────────────────────────────────────────────────────────
  static String get folders        => _t('الحافظات',           'Folders',          'Ordner');
  static String get addFolder      => _t('إضافة حافظة',        'Add Folder',       'Ordner hinzufügen');
  static String get newFolderTitle => _t('إضافة حافظة جديدة', 'Add New Folder',   'Neuen Ordner hinzufügen');
  static String get folderNameHint => _t('اسم الحافظة',        'Folder Name',      'Ordnername');
  static String get create         => _t('إنشاء',              'Create',           'Erstellen');
  static String get filesUnit      => _t('ملف',                'files',            'Dateien');

  // ── Camera ───────────────────────────────────────────────────────────────────
  static String get scanner        => _t('مسح ضوئي',              'Scanner',                     'Scanner');
  static String get auto           => _t('تلقائي',                 'Auto',                        'Automatisch');
  static String get manual         => _t('يدوي',                   'Manual',                      'Manuell');
  static String get placeDocument  => _t('ضع المستند في الإطار',  'Place document in frame',     'Dokument im Rahmen platzieren');
  static String get capturing      => _t('جارٍ التقاط...',        'Capturing...',                'Aufnehmen...');
  static String get adjustEdges    => _t('ضبط حواف الصورة',       'Adjust Edges',                'Kanten anpassen');
  static String get apply          => _t('تطبيق',                  'Apply',                       'Anwenden');
  static String get viewOriginal   => _t('عرض الأصلي',            'View Original',               'Original anzeigen');
  static String get addScan        => _t('إضافة مسح ضوئي',        'Add Scan',                    'Scan hinzufügen');
  static String get save           => _t('حفظ',                    'Save',                        'Speichern');
  static String get pageUnit       => _t('صفحة',                   'page',                        'Seite');
  static String get fileNameHint   => _t('اسم الملف (اختياري)',   'File name (optional)',        'Dateiname (optional)');
  static String get chooseFolder   => _t('اختر الحافظة:',         'Choose folder:',              'Ordner wählen:');
  static String get savedSuccess   => _t('تم الحفظ بنجاح',        'Saved successfully',          'Erfolgreich gespeichert');
  static String get inFolder       => _t('في حافظة',              'In folder',                   'Im Ordner');
  static String get share          => _t('مشاركة',                 'Share',                       'Teilen');
  static String get openFile       => _t('فتح الملف',              'Open File',                   'Datei öffnen');
  static String get processing     => _t('جارٍ المعالجة...',      'Processing...',               'Verarbeitung...');
  static String get creatingPdf    => _t('جارٍ إنشاء PDF...',     'Creating PDF...',             'PDF wird erstellt...');
  static String get delete         => _t('حذف',                    'Delete',                      'Löschen');
  static String get resetLabel     => _t('إعادة ضبط',             'Reset',                       'Zurücksetzen');
  static String get topLabel       => _t('الأعلى',                 'Top',                         'Oben');
  static String get bottomLabel    => _t('الأسفل',                 'Bottom',                      'Unten');
  static String get leftLabel      => _t('اليسار',                 'Left',                        'Links');
  static String get rightLabel     => _t('اليمين',                 'Right',                       'Rechts');
  static String get cameraPermission => _t('يجب منح إذن الكاميرا', 'Camera permission required', 'Kamerazugriff erforderlich');
  static String get noCamera       => _t('لا توجد كاميرا',         'No camera found',             'Keine Kamera gefunden');
  static String get cameraError    => _t('خطأ في تشغيل الكاميرا', 'Camera error',                'Kamerafehler');
  static String get captureError   => _t('خطأ في التصوير',         'Capture error',               'Aufnahmefehler');
  static String get saveError      => _t('خطأ في الحفظ: ',         'Save error: ',                'Speicherfehler: ');
  static String get savePdfTitle   => _t('حفظ PDF',                'Save PDF',                    'PDF speichern');

  // ── Scan Filter labels ────────────────────────────────────────────────────────
  static String get filterGrayscale => _t('تدرج رمادي', 'Grayscale', 'Graustufen');
  static String get filterNatural   => _t('طبيعية',     'Natural',   'Natürlich');
  static String get filterClear     => _t('واضح',        'Clear',     'Klar');
  static String get filterNone      => _t('لا شيء',      'None',      'Keiner');

  // ── Main / Camera choice ──────────────────────────────────────────────────────
  static String get chooseCameraMode  => _t('اختر وضع الكاميرا',                         'Choose Camera Mode',                    'Kameramodus wählen');
  static String get normalCamera      => _t('الكاميرا العادية',                           'Regular Camera',                        'Normale Kamera');
  static String get normalCameraDesc  => _t('التقاط صورة وحفظها مباشرة في الحافظة',      'Capture and save directly to folder',   'Aufnehmen und direkt im Ordner speichern');
  static String get scannerDesc       => _t('تلقائي أو يدوي • فلاتر احترافية • تصدير PDF', 'Auto or manual • Pro filters • Export PDF', 'Automatisch oder manuell • Profi-Filter • PDF-Export');
  static String get saveInFolder      => _t('احفظ في حافظة',   'Save in Folder',  'Im Ordner speichern');
  static String get cancel            => _t('إلغاء',            'Cancel',          'Abbrechen');
  static String get openPhoto         => _t('فتح الصورة',       'Open Photo',      'Foto öffnen');
  static String get favoritesTitle    => _t('المفضلة',           'Favorites',       'Favoriten');
  static String get comingSoon        => _t('قريباً...',         'Coming soon...',  'Demnächst...');

  // ── Settings ─────────────────────────────────────────────────────────────────
  static String get settings           => _t('الإعدادات',              'Settings',                      'Einstellungen');
  static String get language           => _t('اللغة',                  'Language',                      'Sprache');
  static String get appLock            => _t('قفل التطبيق',            'App Lock',                      'App-Sperre');
  static String get biometricLock      => _t('القفل البيومتري',         'Biometric Lock',                'Biometrische Sperre');
  static String get about              => _t('حول التطبيق',            'About',                         'Über die App');
  static String get versionLabel       => _t('الإصدار 1.0.0',          'Version 1.0.0',                 'Version 1.0.0');
  static String get enabledLabel       => _t('مفعّل',                  'Enabled',                       'Aktiviert');
  static String get disabledLabel      => _t('معطّل',                  'Disabled',                      'Deaktiviert');
  static String get biometricHint      => _t('استخدم بصمتك أو وجهك',  'Use fingerprint or face',       'Fingerabdruck oder Gesicht');
  static String get biometricUnavailable => _t('البصمة غير متاحة على هذا الجهاز', 'Biometrics not available', 'Biometrie nicht verfügbar');
  static String get biometricAuthReason  => _t(
      'استخدم بصمتك أو وجهك للدخول إلى حافظة ذكية',
      'Use fingerprint or face to unlock Smart Portfolio',
      'Fingerabdruck oder Gesicht zum Entsperren verwenden');
  static String get unlockApp          => _t('فتح التطبيق',              'Unlock',              'Entsperren');
  static String get authFailed         => _t('فشلت المصادقة — اضغط مجدداً', 'Failed — tap to retry', 'Fehlgeschlagen — erneut tippen');
  static String get lockSubtitle       => _t('بصمة • وجه • رمز الجهاز', 'Fingerprint • Face • PIN', 'Fingerabdruck • Gesicht • PIN');

  // ── Cloud Storage ─────────────────────────────────────────────────────────────
  static String get signInWithGoogle  => _t('الدخول بحساب Google',      'Sign in with Google',      'Mit Google anmelden');
  static String get cloudSignInDesc   => _t(
      'سجّل دخولك لحفظ ملفاتك على السحابة والوصول إليها من أي جهاز',
      'Sign in to back up files and access them from any device',
      'Anmelden zum Sichern und Zugriff von jedem Gerät');
  static String get connected         => _t('متصل',                      'Connected',              'Verbunden');
  static String get cloudEmpty        => _t('لا توجد ملفات في السحابة', 'No files in the cloud',  'Keine Dateien in der Cloud');
  static String get uploading         => _t('جارٍ الرفع:',              'Uploading:',             'Hochladen:');
  static String get uploadFile        => _t('رفع ملف',                  'Upload File',            'Datei hochladen');
  static String get downloadFile      => _t('تنزيل',                    'Download',               'Herunterladen');
  static String get signOut           => _t('تسجيل الخروج',             'Sign Out',               'Abmelden');
  static String get deleteConfirm     => _t('هل تريد حذف هذا الملف؟',  'Delete this file?',      'Diese Datei löschen?');
  static String get cloudError        => _t('خطأ في السحابة',           'Cloud error',            'Cloud-Fehler');
  static String get shareLink         => _t('مشاركة الرابط',            'Share Link',             'Link teilen');
  static String get renameFolder      => _t('إعادة تسمية',              'Rename',                 'Umbenennen');
  static String get createFolder      => _t('مجلد جديد',                'New Folder',             'Neuer Ordner');
  static String get sortNameAsc       => _t('الاسم: أ ← ي',            'Name: A → Z',            'Name: A → Z');
  static String get sortNameDesc      => _t('الاسم: ي ← أ',            'Name: Z → A',            'Name: Z → A');
  static String get folderOptions     => _t('خيارات المجلد',            'Folder Options',         'Ordneroptionen');
  static String get fileOptions       => _t('خيارات الملف',             'File Options',           'Dateioptionen');
  static String get openCloudFile     => _t('فتح',                      'Open',                   'Öffnen');
  static String get moveToFolder      => _t('نقل إلى مجلد',            'Move to Folder',         'In Ordner verschieben');
  static String get rootFolder        => _t('الجذر',                    'Root',                   'Stammordner');

  // ── Legal ─────────────────────────────────────────────────────────────────────
  static String get privacyPolicy => _t('سياسة الخصوصية', 'Privacy Policy', 'Datenschutzerklärung');

  // ── Home cards ────────────────────────────────────────────────────────────────
  static String get megaCardTitle    => _t('حافظ على ملفاتك',  'Back up your files',       'Dateien sichern');
  static String get megaCardSubtitle => _t('عبر الإنترنت',     'Online',                   'Online');
  static String get addAlarm         => _t('أضف موعد ☝️',      'Add reminder ☝️',          'Erinnerung ☝️');
  static String get createCv         => _t('إنشاء سيرة ذاتية', 'Create CV',                'Lebenslauf erstellen');
  static String alarmCountLabel(int count, int max) =>
      _t('$count منبه من أصل $max', '$count of $max alarms', '$count von $max Alarmen');

  // ── PDF editor ────────────────────────────────────────────────────────────────
  static String get tapSelectPdf         => _t('اضغط لاختيار ملفات PDF للدمج', 'Tap to select PDF files',          'PDF-Dateien auswählen');
  static String get selectPdfFiles       => _t('اختر ملفات PDF',                'Select PDF files',                 'PDF-Dateien wählen');
  static String get addMore              => _t('إضافة المزيد',                  'Add more',                         'Weitere hinzufügen');
  static String get optionalAutoName     => _t('اختياري — سيُوضع اسم تلقائي', 'Optional — auto-named',            'Optional — automatischer Name');
  static String get saveIn               => _t('حفظ في:',                       'Save in:',                         'Speichern in:');
  static String get chooseFolderRequired => _t('اختر الحافظة (مطلوب)',          'Choose folder (required)',          'Ordner wählen (erforderlich)');
  static String get selectAtLeast2Pdf    => _t('اختر ملفين PDF على الأقل',      'Select at least 2 PDF files',      'Mindestens 2 PDF-Dateien wählen');
  static String get merging              => _t('جارٍ الدمج...',                 'Merging...',                       'Zusammenführen...');
  static String mergePdfCount(int n)     => _t('دمج $n ملفات',                 'Merge $n files',                   '$n Dateien zusammenführen');
  static String get atLeast2             => _t('اختر ملفين على الأقل',          'Select at least 2',                'Mindestens 2 auswählen');
  static String get tapSelectImages      => _t('اضغط لاختيار الصور',           'Tap to select images',             'Bilder zum Auswählen tippen');
  static String get clearAll             => _t('مسح الكل',                      'Clear all',                        'Alle löschen');
  static String get selectImages         => _t('اختر الصور',                   'Select images',                    'Bilder auswählen');
  static String get converting           => _t('جارٍ التحويل...',              'Converting...',                    'Konvertieren...');
  static String get savingFile           => _t('جارٍ الحفظ...',                'Saving...',                        'Speichern...');
  static String get chooseFolderDialog   => _t('اختر الحافظة',                 'Choose folder',                    'Ordner wählen');
  static String get edited               => _t('معدّلة',                        'Edited',                           'Bearbeitet');
  static String get chooseFolderFirst    => _t('اختر الحافظة أولاً',           'Choose a folder first',            'Zuerst Ordner auswählen');
  static String convertImagesCount(int n) => _t('تحويل $n صورة إلى PDF',       'Convert $n image(s) to PDF',       '$n Bild(er) zu PDF konvertieren');
  static String get selectImageFirst     => _t('اختر صوراً أولاً',             'Select images first',              'Zuerst Bilder auswählen');
  static String processingImage(int i, int total) =>
      _t('معالجة صورة $i من $total...', 'Processing image $i of $total...', 'Bild $i von $total verarbeiten...');
  static String editedCount(int n)        => _t('$n معدّلة', '$n edited', '$n bearbeitet');
  static String imagesCount(int n)        => _t('$n صورة',   '$n image(s)', '$n Bild(er)');
  static String get inFolderQuoted        => _t('في حافظة',   'In folder',  'Im Ordner');

  // ── Alarm editor ─────────────────────────────────────────────────────────────
  static String get newAlarm       => _t('منبه جديد',             'New Alarm',              'Neuer Alarm');
  static String get editAlarm      => _t('تعديل المنبه',           'Edit Alarm',             'Alarm bearbeiten');
  static String get tapChangeTime  => _t('اضغط لتغيير الوقت',    'Tap to change time',     'Zeit ändern');
  static String get alarmNameLabel => _t('اسم المنبه',             'Alarm name',             'Alarmname');
  static String get earlyReminder  => _t('التذكير المسبق',         'Early reminder',         'Frühzeitige Erinnerung');
  static String get atTime         => _t('عند الموعد',             'At time',                'Zum Zeitpunkt');
  static String get before3Hours   => _t('قبل 3 ساعات',           '3 hours before',         '3 Stunden vorher');
  static String get before4Hours   => _t('قبل 4 ساعات',           '4 hours before',         '4 Stunden vorher');
  static String get alarmTone      => _t('نغمة المنبه',            'Alarm tone',             'Alarmton');
  static String get fromDevice     => _t('من الجهاز',              'From device',            'Vom Gerät');
  static String get attachedFile   => _t('ملف مرتبط',             'Attached file',          'Angehängte Datei');
  static String get enterAlarmName => _t('أدخل اسم المنبه',       'Enter alarm name',       'Alarmnamen eingeben');
  static String get deviceTone     => _t('نغمة الجهاز',            'Device tone',            'Geräteton');
  static String toneName(int n)    => _t('نغمة $n',               'Tone $n',                'Ton $n');
  static String get photosLabel    => _t('صور',                    'Photos',                 'Fotos');
  static String get documentsLabel => _t('مستندات',               'Docs',                   'Dokumente');
  static String get takePhoto      => _t('التقاط صورة',           'Take Photo',             'Foto aufnehmen');
  static String get saveAlarm         => _t('حفظ المنبه',            'Save Alarm',             'Alarm speichern');
  static String get smartAlarms       => _t('المنبهات الذكية',       'Smart Alarms',           'Smarte Alarme');
  static String get newAlarmBtn       => _t('منبه جديد',             'New Alarm',              'Neuer Alarm');
  static String get deleteAlarm       => _t('حذف المنبه',            'Delete Alarm',           'Alarm löschen');
  static String deleteAlarmConfirm(String label) =>
      _t('هل تريد حذف "$label"؟', 'Delete "$label"?', '"$label" löschen?');
  static String get noAlarms          => _t('لا توجد منبهات بعد',   'No alarms yet',          'Noch keine Alarme');
  static String get addAlarmHint      => _t('اضغط + لإضافة منبه جديد', 'Tap + to add an alarm', 'Tippe + um einen Alarm hinzuzufügen');
  static String get alarmUnit         => _t('منبه',                  'alarms',                 'Alarme');
  static String get appImages         => _t('صور التطبيق',           'App Photos',             'App-Fotos');
  static String get allLabel          => _t('الكل',                  'All',                    'Alle');
  static String get noImagesSection   => _t('لا توجد صور في هذا القسم', 'No photos in this section', 'Keine Fotos in diesem Abschnitt');
  static String get takeNewPhoto      => _t('يمكنك التقاط صورة جديدة', 'Take a new photo',    'Neues Foto aufnehmen');
  static String get openGallery       => _t('فتح المعرض',            'Open Gallery',           'Galerie öffnen');
  static String get appDocuments      => _t('مستندات التطبيق',       'App Documents',          'App-Dokumente');
  static String get noDocuments       => _t('لا توجد مستندات محفوظة', 'No saved documents',   'Keine gespeicherten Dokumente');
  static String get saveDocsFirst     => _t('احفظ ملفات PDF أو مستندات في التطبيق أولاً', 'Save PDF or documents in the app first', 'Zuerst PDF oder Dokumente in der App speichern');
  static String get noFilesSection    => _t('لا توجد ملفات في هذا القسم', 'No files in this section', 'Keine Dateien in diesem Abschnitt');

  // ── CV builder ────────────────────────────────────────────────────────────────
  static String get chooseTemplate   => _t('اختر قالب السيرة الذاتية', 'Choose CV Template',                      'CV-Vorlage wählen');
  static String get templatesSubtitle => _t('5 قوالب احترافية — اختر ما يناسبك', '5 professional templates — pick yours', '5 professionelle Vorlagen — wähle deine');
  static String get startFilling     => _t('ابدأ بتعبئة البيانات',     'Start filling in data',                   'Daten einfüllen');
  static String get selectedLabel    => _t('محدد',                      'Selected',                                'Ausgewählt');

  // ── Folder display names (filesystem stays Arabic, UI translates) ─────────────
  static String folderDisplayName(String fsName) {
    const map = {
      'الصور':            ('الصور',           'Photos',              'Fotos'),
      'المستندات':        ('المستندات',       'Documents',           'Dokumente'),
      'فواتير':           ('فواتير',          'Bills',               'Rechnungen'),
      'مواعيد حكومية':   ('مواعيد حكومية',   'Government Apts',     'Behördentermine'),
      'مواعيدي الخاصة':  ('مواعيدي الخاصة',  'Personal Apts',       'Persönliche Termine'),
      'أوراق عمل':        ('أوراق عمل',       'Work Papers',         'Arbeitsunterlagen'),
      'منوعات':           ('منوعات',          'Miscellaneous',       'Sonstiges'),
      'مواعيد طبيب':      ('مواعيد طبيب',     'Doctor Apts',         'Arzttermine'),
    };
    final t = map[fsName];
    if (t == null) return fsName;
    return _t(t.$1, t.$2, t.$3);
  }
}

// ── Locale-aware mixin ────────────────────────────────────────────────────────
// Add `with LocaleAware<T>` to any State that displays S.xxx strings.

mixin LocaleAware<T extends StatefulWidget> on State<T> {
  void _onLocaleChange() => setState(() {});

  @override
  void initState() {
    super.initState();
    LocaleService.notifier.addListener(_onLocaleChange);
  }

  @override
  void dispose() {
    LocaleService.notifier.removeListener(_onLocaleChange);
    super.dispose();
  }
}
