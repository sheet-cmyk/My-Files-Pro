import 'package:flutter/material.dart';
import '../services/locale_service.dart';

class S {
  static bool get isAr => LocaleService.notifier.value.languageCode != 'en';
  static TextDirection get textDir =>
      isAr ? TextDirection.rtl : TextDirection.ltr;

  // ── App ──────────────────────────────────────────────────────────────────────
  static String get appName => isAr ? 'حافظة ذكية' : 'Smart Portfolio';

  // ── Navigation ───────────────────────────────────────────────────────────────
  static String get navHome      => isAr ? 'الرئيسية' : 'Home';
  static String get navFiles     => isAr ? 'الملفات'  : 'Files';
  static String get navCamera    => isAr ? 'مسح ضوئي' : 'Scanner';
  static String get navPhoto     => isAr ? 'الكاميرا' : 'Camera';
  static String get navFavorites => isAr ? 'المفضلة'  : 'Favorites';

  // ── Home Screen ──────────────────────────────────────────────────────────────
  static String get welcome        => isAr ? 'مرحبًا بك!'                   : 'Welcome!';
  static String get manageFiles    => isAr ? 'إدارة ملفاتك بسهولة وأمان'    : 'Manage files easily and safely';
  static String get cloudStorage   => isAr ? 'مخزن السحابة'                  : 'Cloud Storage';
  static String get offline        => isAr ? 'غير متصل'                      : 'Unavailable';
  static String get internalStorage => isAr ? 'التخزين الداخلي'              : 'Internal Storage';
  static String get loading        => isAr ? 'جارٍ التحميل...'              : 'Loading...';
  static String get failedRead     => isAr ? 'تعذّر القراءة'                 : 'Failed to read';
  static String get available      => isAr ? 'متاح'                          : 'available';
  static String get of             => isAr ? 'من'                            : 'of';
  static String get alertCard      => isAr ? 'تنبيه'                         : 'Alerts';
  static String get photosDocuments => isAr ? 'مستندات وصور'                 : 'Photos & Docs';
  static String get imagesToPdf    => isAr ? 'تحويل الصور إلى PDF'           : 'Images to PDF';
  static String get mergePdf       => isAr ? 'دمج ملفات PDF'                 : 'Merge PDF Files';
  static String get wordEditor      => isAr ? 'تعديل ملفات وورد'              : 'Edit Word Files';

  // ── Word Editor ───────────────────────────────────────────────────────────────
  static String get wordEditorTitle     => isAr ? 'مستند جديد'                 : 'New Document';
  static String get wordEditorOpen      => isAr ? 'فتح ملف وورد'               : 'Open Word File';
  static String get wordEditorSave      => isAr ? 'حفظ'                        : 'Save';
  static String get wordEditorSaveAs    => isAr ? 'حفظ باسم...'                : 'Save As...';
  static String get wordEditorExportPdf => isAr ? 'تصدير PDF'                  : 'Export as PDF';
  static String get wordEditorInsertImg => isAr ? 'إدراج صورة'                 : 'Insert Image';
  static String get wordEditorSuggest   => isAr ? 'اقتراحات ذكية'              : 'Smart Tips';
  static String get wordEditorFileName  => isAr ? 'اسم الملف'                  : 'File Name';
  static String get wordEditorPlaceholder => isAr ? 'ابدأ الكتابة هنا...'      : 'Start typing here...';
  static String get wordEditorWords     => isAr ? 'الكلمات'                    : 'Words';
  static String get wordEditorSavedOk   => isAr ? 'تم الحفظ بنجاح ✓'          : 'Saved successfully ✓';
  static String get wordEditorNoSuggestions => isAr ? 'النص رائع! لا اقتراحات.' : 'Looks great! No suggestions.';
  static String get wordEditorNew       => isAr ? 'مستند جديد'                 : 'New Document';
  static String get wordEditorShare     => isAr ? 'مشاركة'                     : 'Share';
  static String get imagesUnit     => isAr ? 'صورة'                          : 'images';
  static String get documentsUnit  => isAr ? 'مستند'                         : 'docs';

  // ── Folders Screen ───────────────────────────────────────────────────────────
  static String get folders        => isAr ? 'الحافظات'                      : 'Folders';
  static String get addFolder      => isAr ? 'إضافة حافظة'                   : 'Add Folder';
  static String get newFolderTitle => isAr ? 'إضافة حافظة جديدة'             : 'Add New Folder';
  static String get folderNameHint => isAr ? 'اسم الحافظة'                   : 'Folder Name';
  static String get create         => isAr ? 'إنشاء'                         : 'Create';
  static String get filesUnit      => isAr ? 'ملف'                           : 'files';

  // ── Camera ───────────────────────────────────────────────────────────────────
  static String get scanner        => isAr ? 'مسح ضوئي'                      : 'Scanner';
  static String get auto           => isAr ? 'تلقائي'                        : 'Auto';
  static String get manual         => isAr ? 'يدوي'                          : 'Manual';
  static String get placeDocument  => isAr ? 'ضع المستند في الإطار'          : 'Place document in frame';
  static String get capturing      => isAr ? 'جارٍ التقاط...'               : 'Capturing...';
  static String get adjustEdges    => isAr ? 'ضبط حواف الصورة'               : 'Adjust Edges';
  static String get apply          => isAr ? 'تطبيق'                         : 'Apply';
  static String get viewOriginal   => isAr ? 'عرض الأصلي'                    : 'View Original';
  static String get addScan        => isAr ? 'إضافة مسح ضوئي'                : 'Add Scan';
  static String get save           => isAr ? 'حفظ'                           : 'Save';
  static String get pageUnit       => isAr ? 'صفحة'                          : 'page';
  static String get fileNameHint   => isAr ? 'اسم الملف (اختياري)'           : 'File name (optional)';
  static String get chooseFolder   => isAr ? 'اختر الحافظة:'                 : 'Choose folder:';
  static String get savedSuccess   => isAr ? 'تم الحفظ بنجاح'                : 'Saved successfully';
  static String get inFolder       => isAr ? 'في حافظة'                      : 'In folder';
  static String get share          => isAr ? 'مشاركة'                        : 'Share';
  static String get openFile       => isAr ? 'فتح الملف'                     : 'Open File';
  static String get processing     => isAr ? 'جارٍ المعالجة...'             : 'Processing...';
  static String get creatingPdf    => isAr ? 'جارٍ إنشاء PDF...'            : 'Creating PDF...';
  static String get delete         => isAr ? 'حذف'                           : 'Delete';
  static String get resetLabel     => isAr ? 'إعادة ضبط'                     : 'Reset';
  static String get topLabel       => isAr ? 'الأعلى'                        : 'Top';
  static String get bottomLabel    => isAr ? 'الأسفل'                        : 'Bottom';
  static String get leftLabel      => isAr ? 'اليسار'                        : 'Left';
  static String get rightLabel     => isAr ? 'اليمين'                        : 'Right';
  static String get cameraPermission => isAr ? 'يجب منح إذن الكاميرا'       : 'Camera permission required';
  static String get noCamera       => isAr ? 'لا توجد كاميرا'                : 'No camera found';
  static String get cameraError    => isAr ? 'خطأ في تشغيل الكاميرا'         : 'Camera error';
  static String get captureError   => isAr ? 'خطأ في التصوير'                : 'Capture error';
  static String get saveError      => isAr ? 'خطأ في الحفظ: '               : 'Save error: ';
  static String get savePdfTitle   => isAr ? 'حفظ PDF'                       : 'Save PDF';

  // ── Scan Filter labels ────────────────────────────────────────────────────────
  static String get filterGrayscale => isAr ? 'تدرج رمادي' : 'Grayscale';
  static String get filterNatural   => isAr ? 'طبيعية'     : 'Natural';
  static String get filterClear     => isAr ? 'واضح'        : 'Clear';
  static String get filterNone      => isAr ? 'لا شيء'      : 'None';

  // ── Main / Camera choice ──────────────────────────────────────────────────────
  static String get chooseCameraMode  => isAr ? 'اختر وضع الكاميرا'                                            : 'Choose Camera Mode';
  static String get normalCamera      => isAr ? 'الكاميرا العادية'                                             : 'Regular Camera';
  static String get normalCameraDesc  => isAr ? 'التقاط صورة وحفظها مباشرة في الحافظة'                         : 'Capture and save directly to folder';
  static String get scannerDesc       => isAr ? 'تلقائي أو يدوي • فلاتر احترافية • تصدير PDF'                 : 'Auto or manual • Pro filters • Export PDF';
  static String get saveInFolder      => isAr ? 'احفظ في حافظة'                                               : 'Save in Folder';
  static String get cancel            => isAr ? 'إلغاء'                                                       : 'Cancel';
  static String get openPhoto         => isAr ? 'فتح الصورة'                                                  : 'Open Photo';
  static String get favoritesTitle    => isAr ? 'المفضلة'                                                     : 'Favorites';
  static String get comingSoon        => isAr ? 'قريباً...'                                                   : 'Coming soon...';

  // ── Settings ─────────────────────────────────────────────────────────────────
  static String get settings           => isAr ? 'الإعدادات'               : 'Settings';
  static String get language           => isAr ? 'اللغة'                   : 'Language';
  static String get appLock            => isAr ? 'قفل التطبيق'             : 'App Lock';
  static String get biometricLock      => isAr ? 'القفل البيومتري'          : 'Biometric Lock';
  static String get about              => isAr ? 'حول التطبيق'             : 'About';
  static String get versionLabel       => isAr ? 'الإصدار 1.0.0'           : 'Version 1.0.0';
  static String get enabledLabel       => isAr ? 'مفعّل'                   : 'Enabled';
  static String get disabledLabel      => isAr ? 'معطّل'                   : 'Disabled';
  static String get biometricHint      => isAr ? 'استخدم بصمتك أو وجهك'   : 'Use fingerprint or face';
  static String get biometricUnavailable => isAr ? 'البصمة غير متاحة على هذا الجهاز' : 'Biometrics not available';
  static String get biometricAuthReason  => isAr
      ? 'استخدم بصمتك أو وجهك للدخول إلى حافظة ذكية'
      : 'Use fingerprint or face to unlock Smart Portfolio';
  static String get unlockApp          => isAr ? 'فتح التطبيق'             : 'Unlock';
  static String get authFailed         => isAr ? 'فشلت المصادقة — اضغط مجدداً' : 'Failed — tap to retry';
  static String get lockSubtitle       => isAr ? 'بصمة • وجه • رمز الجهاز'  : 'Fingerprint • Face • PIN';

  // ── Cloud Storage ─────────────────────────────────────────────────────────────
  static String get signInWithGoogle  => isAr ? 'الدخول بحساب Google'         : 'Sign in with Google';
  static String get cloudSignInDesc   => isAr ? 'سجّل دخولك لحفظ ملفاتك على السحابة والوصول إليها من أي جهاز' : 'Sign in to back up files and access them from any device';
  static String get connected         => isAr ? 'متصل'                         : 'Connected';
  static String get cloudEmpty        => isAr ? 'لا توجد ملفات في السحابة'     : 'No files in the cloud';
  static String get uploading         => isAr ? 'جارٍ الرفع:'                  : 'Uploading:';
  static String get uploadFile        => isAr ? 'رفع ملف'                      : 'Upload File';
  static String get downloadFile      => isAr ? 'تنزيل'                        : 'Download';
  static String get signOut           => isAr ? 'تسجيل الخروج'                 : 'Sign Out';
  static String get deleteConfirm     => isAr ? 'هل تريد حذف هذا الملف؟'       : 'Delete this file?';
  static String get cloudError        => isAr ? 'خطأ في السحابة'               : 'Cloud error';
  static String get shareLink         => isAr ? 'مشاركة الرابط'                : 'Share Link';
  static String get renameFolder      => isAr ? 'إعادة تسمية'                  : 'Rename';
  static String get createFolder      => isAr ? 'مجلد جديد'                    : 'New Folder';
  static String get sortNameAsc       => isAr ? 'الاسم: أ ← ي'                 : 'Name: A → Z';
  static String get sortNameDesc      => isAr ? 'الاسم: ي ← أ'                 : 'Name: Z → A';
  static String get folderOptions     => isAr ? 'خيارات المجلد'                : 'Folder Options';
  static String get fileOptions       => isAr ? 'خيارات الملف'                 : 'File Options';
  static String get openCloudFile     => isAr ? 'فتح'                          : 'Open';
  static String get moveToFolder      => isAr ? 'نقل إلى مجلد'                 : 'Move to Folder';
  static String get rootFolder        => isAr ? 'الجذر'                        : 'Root';

  // ── Legal ─────────────────────────────────────────────────────────────────────
  static String get privacyPolicy     => isAr ? 'سياسة الخصوصية'              : 'Privacy Policy';
}
