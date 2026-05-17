import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:google_fonts/google_fonts.dart';
import 'screens/home_screen.dart';
import 'screens/files_manager_screen.dart';
import 'screens/camera_screen.dart';
import 'screens/lock_screen.dart';
import 'services/storage_service.dart';
import 'services/locale_service.dart';
import 'services/biometric_service.dart';
import 'l10n/strings.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await LocaleService.init();
  await BiometricService.init();
  await StorageService.initFolders();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(const FileManagerApp());
}

// ─── Root App ─────────────────────────────────────────────────────────────────

class FileManagerApp extends StatefulWidget {
  const FileManagerApp({super.key});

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
      title: S.appName,
      debugShowCheckedModeBanner: false,
      locale: locale,
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFE8904A),
          brightness: Brightness.light,
        ),
        textTheme: GoogleFonts.cairoTextTheme(),
        useMaterial3: true,
      ),
      home: const MainNavigationScreen(),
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
  int _navIndex = 0;
  DateTime? _backgroundedAt;
  OverlayEntry? _lockEntry;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _screens = [HomeScreen(), FilesManagerScreen(), _FavoritesPlaceholder()];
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

  int get _stackIndex {
    if (_navIndex == 3) return 2;
    if (_navIndex < 2) return _navIndex;
    return 0;
  }

  void _onTabTapped(int index) {
    if (index == 2) {
      Navigator.of(context).push(MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const CameraScreen(),
      ));
      return;
    }
    setState(() => _navIndex = index);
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
                icon: const Icon(Icons.home_rounded), label: S.navHome),
            BottomNavigationBarItem(
                icon: const Icon(Icons.folder_rounded), label: S.navFiles),
            BottomNavigationBarItem(
                icon: const Icon(Icons.document_scanner_rounded),
                label: S.navCamera),
            BottomNavigationBarItem(
                icon: const Icon(Icons.star_rounded), label: S.navFavorites),
          ],
        ),
      ),
    );
  }
}

// ─── Favorites placeholder ────────────────────────────────────────────────────

class _FavoritesPlaceholder extends StatelessWidget {
  const _FavoritesPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Text('⭐', style: TextStyle(fontSize: 64)),
        const SizedBox(height: 16),
        Text(S.favoritesTitle,
            style: GoogleFonts.cairo(
                fontSize: 22,
                fontWeight: FontWeight.w700,
                color: Colors.black54)),
        const SizedBox(height: 8),
        Text(S.comingSoon,
            style: GoogleFonts.cairo(fontSize: 15, color: Colors.black38)),
      ]),
    );
  }
}
