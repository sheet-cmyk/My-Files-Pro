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
import 'screens/alarm_screen.dart';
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

  // AlarmService.init() is fast (no network) — run it first so we can detect
  // alarm launches before any heavy initialization.
  await AlarmService.init();
  final launchAlarm = await AlarmService.checkLaunchNotification();

  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  if (launchAlarm != null) {
    // Alarm fast path: AlarmRingScreen needs only LocaleService (for font).
    // Skip Firebase, biometric, and storage — they are not used on ring screen.
    await LocaleService.init();
    runApp(FileManagerApp(launchAlarm: launchAlarm));
    return;
  }

  // Normal launch: full initialization.
  await Firebase.initializeApp();
  await LocaleService.init();
  await BiometricService.init();
  await StorageService.initFolders();
  runApp(FileManagerApp(launchAlarm: null));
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
        Locale('de'),
      ],
      localeResolutionCallback: (locale, supported) {
        if (locale == null) return supported.first;
        final code = locale.languageCode;
        if (['ar', 'en', 'de'].contains(code)) {
          return supported.firstWhere((l) => l.languageCode == code,
              orElse: () => const Locale('en'));
        }
        return const Locale('en');
      },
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
    await AlarmScreen.newAlarmWithImage(context, photo.path);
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
