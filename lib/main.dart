import 'dart:io';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import 'screens/home_screen.dart';
import 'screens/folders_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/lock_screen.dart';
import 'services/storage_service.dart';
import 'services/locale_service.dart';
import 'services/biometric_service.dart';
import 'services/alarm_service.dart';
import 'screens/alarm_ring_screen.dart';
import 'l10n/strings.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await LocaleService.init();
  await BiometricService.init();
  await StorageService.initFolders();
  await AlarmService.init();

  // Check BEFORE runApp — if launched by alarm notification, open ring screen
  // directly without flashing HomeScreen first.
  final launchAlarm = await AlarmService.checkLaunchNotification();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(FileManagerApp(launchAlarm: launchAlarm));
}

// ─── Root App ─────────────────────────────────────────────────────────────────

class FileManagerApp extends StatefulWidget {
  final AlarmModel? launchAlarm;
  const FileManagerApp({super.key, this.launchAlarm});

  @override
  State<FileManagerApp> createState() => _FileManagerAppState();
}

class _FileManagerAppState extends State<FileManagerApp> {
  @override
  void initState() {
    super.initState();
    LocaleService.notifier.addListener(_rebuild);
  }

  @override
  void dispose() {
    LocaleService.notifier.removeListener(_rebuild);
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final locale = LocaleService.notifier.value;
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: S.appName,
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: const [
        Locale('ar'),
        Locale('en'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        FlutterQuillLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE8904A),
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.cairoTextTheme(),
        useMaterial3: true,
      ),
      home: widget.launchAlarm != null
          ? AlarmRingScreen(alarm: widget.launchAlarm!)
          : const MainNavigationScreen(),
    );
  }
}

// ─── Main Navigation ──────────────────────────────────────────────────────────

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen>
    with WidgetsBindingObserver {
  int _navIndex = 3;
  DateTime? _backgroundedAt;
  OverlayEntry? _lockEntry;
  final _picker = ImagePicker();

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _screens = [FoldersScreen(), HomeScreen()];

    AlarmService.onAlarmTapped = (alarm) {
      appNavigatorKey.currentState?.push(MaterialPageRoute(
        builder: (_) => AlarmRingScreen(alarm: alarm),
        fullscreenDialog: true,
      ));
    };

    WidgetsBinding.instance.addPostFrameCallback((_) => _checkLock());
    LocaleService.notifier.addListener(_rebuild);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    LocaleService.notifier.removeListener(_rebuild);
    _lockEntry?.remove();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _backgroundedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final diff = DateTime.now()
          .difference(_backgroundedAt ?? DateTime.now())
          .inSeconds;
      if (diff > 30) _checkLock();
    }
  }

  void _checkLock() {
    if (!BiometricService.isEnabled || _lockEntry != null) return;
    _lockEntry = OverlayEntry(
      builder: (_) => AppLockScreen(
        onUnlocked: () {
          _lockEntry?.remove();
          _lockEntry = null;
        },
      ),
    );
    Overlay.of(context).insert(_lockEntry!);
  }

  // Nav indices: 0=Files  1=RealCamera  2=ScanCamera  3=Home
  // RTL visual : Home | ScanCamera | RealCamera | Files
  int get _stackIndex => _navIndex == 0 ? 0 : 1;

  void _onTabTapped(int index) {
    if (index == 1) {
      _openRealCamera();
      return;
    }
    if (index == 2) {
      Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const CameraScreen(),
      ));
      return;
    }
    setState(() => _navIndex = index);
  }

  Future<void> _openRealCamera() async {
    final XFile? photo =
        await _picker.pickImage(source: ImageSource.camera, imageQuality: 95);
    if (photo == null || !mounted) return;
    await _showSavePhotoDialog(photo);
  }

  Future<void> _showSavePhotoDialog(XFile photo) async {
    final folders = await StorageService.getFolders();
    if (!mounted) return;

    Directory? chosen;
    String? pickedPath;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => Directionality(
          textDirection: S.textDir,
          child: AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
            backgroundColor: const Color(0xFFF5C88A),
            title: Text(S.saveInFolder,
                style: GoogleFonts.cairo(fontWeight: FontWeight.w800)),
            content: SizedBox(
              width: double.maxFinite,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 300),
                child: ListView(
                  shrinkWrap: true,
                  children: folders.map((dir) {
                    final name = StorageService.basename(dir.path);
                    final emoji = StorageService.folderEmojis[name] ?? '📁';
                    final sel = pickedPath == dir.path;
                    return GestureDetector(
                      onTap: () {
                        chosen = dir;
                        setLocal(() => pickedPath = dir.path);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 5),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                        decoration: BoxDecoration(
                          color: sel
                              ? const Color(0xFF1565C0)
                              : Colors.white.withValues(alpha: 0.55),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(children: [
                          Text(emoji, style: const TextStyle(fontSize: 18)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(name,
                                style: GoogleFonts.cairo(
                                    fontWeight: FontWeight.w700,
                                    color: sel
                                        ? Colors.white
                                        : Colors.black87)),
                          ),
                          if (sel)
                            const Icon(Icons.check_rounded,
                                color: Colors.white, size: 18),
                        ]),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(S.cancel,
                    style: GoogleFonts.cairo(color: Colors.black54)),
              ),
              ElevatedButton(
                onPressed: chosen == null ? null : () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0)),
                child: Text(S.save,
                    style: GoogleFonts.cairo(
                        color: Colors.white, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );

    if (chosen != null) {
      final bytes = await File(photo.path).readAsBytes();
      final name = StorageService.generateName('Photo', 'jpg');
      await StorageService.saveBytes(chosen!.path, name, bytes);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('${S.savedSuccess} ${S.inFolder} ${StorageService.basename(chosen!.path)}',
              style: GoogleFonts.cairo()),
          backgroundColor: const Color(0xFF1565C0),
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5C88A),
      body: IndexedStack(index: _stackIndex, children: _screens),
      bottomNavigationBar: _buildBottomNav(),
    );
  }

  Widget _buildBottomNav() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      decoration: BoxDecoration(
        color: const Color(0xFFE8904A),
        borderRadius: BorderRadius.circular(30),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFE8904A).withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Directionality(
        textDirection: S.textDir,
        child: BottomNavigationBar(
          currentIndex: _navIndex,
          onTap: _onTabTapped,
          backgroundColor: Colors.transparent,
          elevation: 0,
          selectedItemColor: Colors.white,
          unselectedItemColor: Colors.white.withValues(alpha: 0.6),
          type: BottomNavigationBarType.fixed,
          selectedLabelStyle:
              GoogleFonts.cairo(fontSize: 12, fontWeight: FontWeight.w600),
          unselectedLabelStyle: GoogleFonts.cairo(fontSize: 11),
          items: [
            BottomNavigationBarItem(
                icon: const Icon(Icons.folder_rounded), label: S.navFiles),
            BottomNavigationBarItem(
                icon: const Icon(Icons.camera_alt_rounded), label: S.navPhoto),
            BottomNavigationBarItem(
                icon: const Icon(Icons.document_scanner_rounded),
                label: S.navCamera),
            BottomNavigationBarItem(
                icon: const Icon(Icons.home_rounded), label: S.navHome),
          ],
        ),
      ),
    );
  }
}
