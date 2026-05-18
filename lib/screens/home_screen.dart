import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'app_files_screen.dart';
import 'favorites_screen.dart';
import 'pdf_editor_screen.dart';
import 'word_editor_screen.dart';
import 'alarm_screen.dart';
import '../cv/screens/cv_template_picker_screen.dart';
import '../services/alarm_service.dart';
import '../widgets/animated_alarm_clock.dart';
import 'settings_overlay.dart';
import '../l10n/strings.dart';
import '../services/cloud_service.dart';
import '../services/app_files_service.dart';
import '../services/mega_service.dart';
import 'cloud_folder_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _ecgController;
  late AnimationController _heartController;
  late Animation<double>   _heartBeat;
  late List<Animation<double>> _cardAnimations;

  static const _channel = MethodChannel('com.example.file_manager_app/storage');

  // Internal storage
  double _totalGB    = 0;
  double _freeGB     = 0;
  double _usedPercent = 0;
  bool   _isLoading  = true;
  bool   _hasError   = false;

  // Cloud / Drive
  double _cloudUsedGB   = 0;
  double _cloudTotalGB  = 15.0;
  bool   _isCloudLoading = false;

  // MEGA storage
  MegaStorageInfo? _megaInfo;

  // App files
  int  _appFileCount   = 0;
  bool _appFilesLoading = true;

  // Alarms
  int _alarmCount  = 0;
  int _clockStyle  = 0; // 0–4 saved in SharedPreferences

  // Installed apps status
  final Map<String, bool> _appInstalled = {};

  OverlayEntry? _settingsEntry;

  static const _kDrivePkg = 'com.google.android.apps.docs';
  static const _kMegaPkg  = 'mega.privacy.android.app';

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _ecgController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat();
    _heartController = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    )..repeat();
    _heartBeat = TweenSequence<double>([
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 1.26)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 10),
      TweenSequenceItem(
          tween: Tween(begin: 1.26, end: 0.96)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 10),
      TweenSequenceItem(
          tween: Tween(begin: 0.96, end: 1.13)
              .chain(CurveTween(curve: Curves.easeOut)),
          weight: 9),
      TweenSequenceItem(
          tween: Tween(begin: 1.13, end: 1.0)
              .chain(CurveTween(curve: Curves.easeIn)),
          weight: 9),
      TweenSequenceItem(
          tween: Tween(begin: 1.0, end: 1.0),
          weight: 62),
    ]).animate(_heartController);
    _cardAnimations = List.generate(5, (i) {
      return Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(i * 0.12, 0.6 + i * 0.08,
              curve: Curves.easeOutBack),
        ),
      );
    });
    _loadAll();
  }

  Future<void> _loadAll() async {
    _checkInstalledApps();
    await _loadStorage();
    await _loadCloudQuota();
    await _loadAppFilesCount();
    _refreshAlarmCount();
    await _loadClockStyle();
    _loadMegaInfo();
  }

  Future<void> _loadMegaInfo() async {
    if (!await MegaService.instance.isLoggedIn()) return;
    final ok = await MegaService.instance.restoreSession();
    if (!ok || !mounted) return;
    final info = await MegaService.instance.getStorageInfo();
    if (mounted) setState(() => _megaInfo = info);
  }

  void _refreshAlarmCount() =>
      setState(() => _alarmCount = AlarmService.count);

  Future<void> _loadClockStyle() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _clockStyle = prefs.getInt('alarm_clock_style') ?? 0);
  }

  Future<void> _openAlarms() async {
    await AlarmScreen.open(context);
    _refreshAlarmCount();
  }

  Future<void> _checkInstalledApps() async {
    for (final entry in {
      'drive': _kDrivePkg,
      'mega':  _kMegaPkg,
    }.entries) {
      try {
        final ok = await _channel.invokeMethod<bool>(
            'isAppInstalled', {'package': entry.value}) ?? false;
        if (mounted) setState(() => _appInstalled[entry.key] = ok);
      } catch (_) {
        if (mounted) setState(() => _appInstalled[entry.key] = false);
      }
    }
  }

  Future<void> _launchApp(String package) async {
    // Use PackageManager.getLaunchIntentForPackage — most reliable
    try {
      final launched = await _channel.invokeMethod<bool>(
              'launchApp', {'package': package}) ?? false;
      if (launched) return;
    } catch (_) {}

    // Not installed → Play Store
    final market = Uri.parse('market://details?id=$package');
    if (await canLaunchUrl(market)) {
      await launchUrl(market, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(
        Uri.parse(
            'https://play.google.com/store/apps/details?id=$package'),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  Future<void> _loadStorage() async {
    setState(() { _isLoading = true; _hasError = false; });
    try {
      final Map result = await _channel.invokeMethod('getStorageInfo');
      final double total = result['totalBytes'] as double;
      final double free  = result['freeBytes']  as double;
      final double used  = result['usedBytes']  as double;
      setState(() {
        _totalGB     = total / 1073741824;
        _freeGB      = free  / 1073741824;
        _usedPercent = total > 0 ? (used / total).clamp(0.0, 1.0) : 0;
        _isLoading   = false;
      });
    } catch (_) {
      setState(() { _isLoading = false; _hasError = true; });
    }
    _controller.forward();
  }

  Future<void> _loadCloudQuota() async {
    final cached = await CloudService.getCachedQuota();
    if (cached != null && mounted) {
      setState(() {
        _cloudUsedGB  = cached.usedBytes  / 1073741824;
        _cloudTotalGB = cached.totalBytes / 1073741824;
      });
    }
    if (!CloudService.isSignedIn) return;
    if (mounted) setState(() => _isCloudLoading = true);
    final quota = await CloudService.getDriveQuota();
    if (!mounted) return;
    setState(() {
      if (quota != null) {
        _cloudUsedGB  = quota.usedBytes  / 1073741824;
        _cloudTotalGB = quota.totalBytes / 1073741824;
      }
      _isCloudLoading = false;
    });
  }

  Future<void> _loadAppFilesCount() async {
    if (mounted) setState(() => _appFilesLoading = true);
    final files = await AppFilesService.getAllFiles();
    if (!mounted) return;
    setState(() { _appFileCount = files.length; _appFilesLoading = false; });
  }

  String _fmt(double gb) =>
      gb >= 1 ? '${gb.toStringAsFixed(1)} GB' : '${(gb * 1024).toStringAsFixed(0)} MB';

  void _openSettings() {
    if (_settingsEntry != null) return;
    _settingsEntry = OverlayEntry(
      builder: (_) => SettingsOverlay(
        onClose: () { _settingsEntry?.remove(); _settingsEntry = null; },
        onClockStyleChanged: (style) => setState(() => _clockStyle = style),
      ),
    );
    Overlay.of(context).insert(_settingsEntry!);
  }

  @override
  void dispose() {
    _settingsEntry?.remove();
    _settingsEntry = null;
    _controller.dispose();
    _ecgController.dispose();
    _heartController.dispose();
    super.dispose();
  }

  Future<void> _openGoogleDrive() => _launchApp(_kDrivePkg);

  Future<void> _openMegaFolder() async {
    await Navigator.push(
      context,
      MaterialPageRoute(
          builder: (_) => const CloudFolderScreen(type: CloudFolderType.mega)),
    );
    _loadMegaInfo();
  }

  void _openAppFiles() => Navigator.push(
      context, MaterialPageRoute(builder: (_) => const AppFilesScreen()));

  // ── Cards data ────────────────────────────────────────────────────────────

  List<Map<String, dynamic>> get _cards => [
        // Google Drive
        {
          'title'   : S.cloudStorage,
          'subtitle': _isCloudLoading
              ? S.loading
              : '${_fmt(_cloudUsedGB)} ${S.of} ${_fmt(_cloudTotalGB)}',
          'percent' : (_cloudUsedGB / _cloudTotalGB).clamp(0.0, 1.0),
          'iconType': 'drive',
          'barType' : _isCloudLoading ? 'loading' : 'ecg',
          'ecgColor': const Color(0xFF26A69A),
          'onTap'   : _openGoogleDrive,
          'appKey'  : 'drive',
        },
        // MEGA
        {
          'title'   : 'حافظ على ملفاتك',
          'subtitle': 'عبر الإنترنت',
          'percent' : 0.0,
          'iconType': 'mega',
          'barType' : 'ecg',
          'ecgColor': const Color(0xFFD90007),
          'onTap'   : _openMegaFolder,
        },
        // Internal Storage
        {
          'title'   : S.internalStorage,
          'subtitle': _isLoading
              ? S.loading
              : _hasError
                  ? S.failedRead
                  : '${_fmt(_freeGB)} ${S.available} ${S.of} ${_fmt(_totalGB)}',
          'percent' : _usedPercent,
          'iconType': 'emoji',
          'emoji'   : '🗄️',
          'barType' : _isLoading ? 'loading' : _hasError ? 'none' : 'linear',
          'onTap'   : null,
        },
        // Alerts / Alarms
        {
          'title'   : 'أضف موعد ☝️',
          'subtitle': '$_alarmCount منبه من أصل ${AlarmService.maxAlarms}',
          'percent' : (_alarmCount / AlarmService.maxAlarms).clamp(0.0, 1.0),
          'iconType'    : 'alarm',
          'barType'     : 'alarm',
          'onTap'       : _openAlarms,
        },
        // Photos & Docs (app files)
        {
          'title'   : S.photosDocuments,
          'subtitle': _appFilesLoading
              ? S.loading
              : '$_appFileCount ${S.isAr ? 'ملف' : 'files'}',
          'percent' : 0.0,
          'iconType': 'files',
          'barType' : _appFilesLoading ? 'loading' : 'ecg',
          'ecgColor': const Color(0xFF7B4FDB),
          'onTap'   : _openAppFiles,
        },
      ];

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 16),
                _buildHeader(),
                const SizedBox(height: 24),
                _buildCardsRow(),
                const SizedBox(height: 20),
                _buildConversionButton(title: S.imagesToPdf, isWord: false),
                const SizedBox(height: 14),
                _buildMergeButton(),
                const SizedBox(height: 14),
                _buildWordEditorButton(),
                const SizedBox(height: 14),
                _buildCvButton(),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        _buildHeartButton(),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Row(children: [
            const Text('👋', style: TextStyle(fontSize: 22)),
            const SizedBox(width: 6),
            Text(S.welcome,
                style: GoogleFonts.cairo(
                    fontSize: 22, fontWeight: FontWeight.w800, color: Colors.black87)),
          ]),
          Text(S.manageFiles,
              style: GoogleFonts.cairo(
                  fontSize: 13, color: Colors.black54, fontWeight: FontWeight.w500)),
        ]),
        GestureDetector(
          onTap: _openSettings,
          child: Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFE8904A),
              borderRadius: BorderRadius.circular(14),
              boxShadow: [BoxShadow(
                  color: const Color(0xFFE8904A).withValues(alpha: 0.4),
                  blurRadius: 12, offset: const Offset(0, 4))],
            ),
            child: const Icon(Icons.menu_rounded, color: Colors.white, size: 24),
          ),
        ),
      ],
    );
  }

  Widget _buildCardsRow() {
    final cards = _cards;
    return SizedBox(
      height: 185,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        reverse: true,
        itemCount: cards.length,
        separatorBuilder: (_, __) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          return AnimatedBuilder(
            animation: _cardAnimations[index],
            builder: (context, child) =>
                Transform.scale(scale: _cardAnimations[index].value, child: child),
            child: _buildCard(cards[index]),
          );
        },
      ),
    );
  }

  // ── Icon builders ─────────────────────────────────────────────────────────

  // ── Heart / Favorites button ──────────────────────────────────────────────

  Widget _buildHeartButton() {
    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const FavoritesScreen()),
      ),
      child: AnimatedBuilder(
        animation: _heartController,
        builder: (_, __) {
          final scale = _heartBeat.value;
          final glow  = ((scale - 1.0) / 0.26).clamp(0.0, 1.0);
          return Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.scale(
                scale: scale,
                child: CustomPaint(
                  size: const Size(46, 42),
                  painter: _HeartPainter(glow: glow),
                ),
              ),
              const SizedBox(height: 3),
              ClipRect(
                child: CustomPaint(
                  size: const Size(54, 13),
                  painter: _EcgPainter(
                    progress: _heartController.value,
                    color: const Color(0xFFE53935),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildAlarmIcon(double progress) {
    return AnimatedAlarmClock(
      style:    _clockStyle,
      count:    _alarmCount,
      maxCount: AlarmService.maxAlarms,
      size:     88,
    );
  }

  Widget _buildDriveIcon() => CustomPaint(
        size: const Size(36, 32),
        painter: _DriveLogoPainter(),
      );

  Widget _buildMegaIcon() => Container(
        width: 36, height: 36,
        decoration: const BoxDecoration(
            color: Color(0xFFD90007), shape: BoxShape.circle),
        child: const Center(
          child: Text('M',
              style: TextStyle(
                  color: Colors.white, fontSize: 22,
                  fontWeight: FontWeight.w900, height: 1.0)),
        ),
      );

  Widget _buildFilesIcon() => SizedBox(
        width: 44, height: 44,
        child: Stack(children: [
          Positioned(
            top: 0, left: 0,
            child: _iconBadge(Icons.image_rounded, const Color(0xFF42A5F5), 26),
          ),
          Positioned(
            top: 2, right: 0,
            child: _iconBadge(Icons.picture_as_pdf_rounded, const Color(0xFFE53935), 20),
          ),
          Positioned(
            bottom: 0, left: 6,
            child: _iconBadge(Icons.folder_zip_rounded, const Color(0xFF7B4FDB), 22),
          ),
        ]),
      );

  Widget _iconBadge(IconData icon, Color color, double size) => Container(
        width: size, height: size,
        decoration:
            BoxDecoration(color: color, borderRadius: BorderRadius.circular(7)),
        child: Icon(icon, color: Colors.white, size: size * 0.62),
      );

  Widget _buildAlarmBar(double percent) {
    final Color barColor;
    if (percent <= 0.5) {
      barColor = Color.lerp(Colors.green, Colors.blue, percent * 2)!;
    } else {
      barColor = Color.lerp(Colors.blue, Colors.red, (percent - 0.5) * 2)!;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: percent,
        backgroundColor: Colors.white.withValues(alpha: 0.4),
        color: barColor,
        minHeight: 5,
      ),
    );
  }

  Widget _buildEcgBar(Color color) => LayoutBuilder(
        builder: (_, constraints) {
          final width = constraints.maxWidth;
          return AnimatedBuilder(
            animation: _ecgController,
            builder: (_, __) => ClipRect(
              child: CustomPaint(
                size: Size(width, 22),
                painter: _EcgPainter(
                    progress: _ecgController.value, color: color),
              ),
            ),
          );
        },
      );

  Color _megaRingColor(double percent) {
    if (percent > 85) return Colors.red;
    if (percent > 65) return Colors.orange;
    return Colors.green;
  }

  // ── Card ──────────────────────────────────────────────────────────────────

  Widget _buildCard(Map<String, dynamic> card) {
    final percent   = card['percent']  as double;
    final iconType  = card['iconType'] as String;
    final barType   = card['barType']  as String;
    final ecgColor  = card['ecgColor'] as Color? ?? const Color(0xFF26A69A);
    final VoidCallback? onTap       = card['onTap']       as VoidCallback?;
    final VoidCallback? onLongPress = card['onLongPress'] as VoidCallback?;
    final appKey    = card['appKey']   as String?;
    final isInstalled = appKey != null && (_appInstalled[appKey] ?? false);

    final isLinear  = barType == 'linear';
    final isEcg     = barType == 'ecg';
    final isLoading = barType == 'loading';
    final isAlarm   = barType == 'alarm';
    final percentInt = (percent * 100).toInt();

    final linearColor = percent > 0.85
        ? Colors.red
        : percent > 0.65
            ? Colors.orange
            : const Color(0xFF4A90D9);

    Widget iconWidget;
    switch (iconType) {
      case 'drive': iconWidget = _buildDriveIcon(); break;
      case 'mega':  iconWidget = _buildMegaIcon();  break;
      case 'files': iconWidget = _buildFilesIcon(); break;
      case 'alarm': iconWidget = _buildAlarmIcon(percent); break;
      default:
        iconWidget = Text(card['emoji'] as String,
            style: const TextStyle(fontSize: 28));
    }

    return GestureDetector(
      onTap:       onTap,
      onLongPress: onLongPress,
      child: Container(
        width: 132,
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
              color: isInstalled
                  ? Colors.green.withValues(alpha: 0.7)
                  : Colors.white.withValues(alpha: 0.6),
              width: isInstalled ? 2.0 : 1.5),
          boxShadow: [BoxShadow(
              color: (isInstalled ? Colors.green : Colors.orange)
                  .withValues(alpha: 0.18),
              blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon circle with installed badge
              Stack(clipBehavior: Clip.none, children: [
                Container(
                  width: iconType == 'alarm' ? 104 : 62,
                  height: iconType == 'alarm' ? 104 : 62,
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.5),
                      shape: BoxShape.circle),
                  child: Center(
                    child: isLoading
                        ? const SizedBox(
                            width: 24, height: 24,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.5, color: Color(0xFFE8904A)))
                        : iconWidget,
                  ),
                ),
                // Circular MEGA storage ring
                if (iconType == 'mega')
                  SizedBox(
                    width: 62, height: 62,
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(
                        begin: 0.0,
                        end: _megaInfo != null
                            ? (_megaInfo!.usedPercent / 100.0).clamp(0.0, 1.0)
                            : 0.0,
                      ),
                      duration: const Duration(milliseconds: 900),
                      curve: Curves.easeOut,
                      builder: (_, v, __) => CircularProgressIndicator(
                        value: v,
                        strokeWidth: 4.5,
                        backgroundColor:
                            Colors.white.withValues(alpha: 0.35),
                        valueColor: AlwaysStoppedAnimation(
                          _megaInfo != null
                              ? _megaRingColor(v * 100)
                              : Colors.transparent,
                        ),
                      ),
                    ),
                  ),
                if (isInstalled)
                  Positioned(
                    bottom: 0, right: 0,
                    child: Container(
                      width: 20, height: 20,
                      decoration: BoxDecoration(
                        color: Colors.green,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                      child: const Icon(Icons.check_rounded,
                          size: 13, color: Colors.white),
                    ),
                  ),
              ]),
              const SizedBox(height: 6),

              // Percentage / count badge (hidden for alarm)
              if (iconType != 'alarm')
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isLinear && percent > 0.85)
                        ? Colors.red.withValues(alpha: 0.8)
                        : Colors.white.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isLoading
                        ? '...'
                        : isLinear
                            ? '$percentInt%'
                            : iconType == 'files'
                                ? '$_appFileCount'
                                : iconType == 'mega'
                                    ? '25GB FREE'
                                    : '$percentInt%',
                    style: GoogleFonts.cairo(
                        fontSize: 13, fontWeight: FontWeight.w800,
                        color: (isLinear && percent > 0.85)
                            ? Colors.white : Colors.black87),
                  ),
                )
              else
                const SizedBox.shrink(),
              const SizedBox(height: 4),

              // Bar area
              if (isLinear) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                      value: percent,
                      backgroundColor: Colors.white.withValues(alpha: 0.4),
                      color: linearColor,
                      minHeight: 5),
                ),
                const SizedBox(height: 2),
              ] else if (isEcg) ...[
                _buildEcgBar(ecgColor),
                const SizedBox(height: 2),
              ] else if (isAlarm) ...[
                _buildAlarmBar(percent),
                const SizedBox(height: 2),
              ] else
                const SizedBox(height: 7),

              // Title
              Text(card['title'] as String,
                  style: GoogleFonts.cairo(
                      fontSize: iconType == 'mega' ? 10.0 : 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),

              // Subtitle
              Text(card['subtitle'] as String,
                  style: iconType == 'alarm'
                      ? GoogleFonts.cairo(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: Colors.black87)
                      : iconType == 'mega'
                          ? GoogleFonts.cairo(
                              fontSize: 10.0,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87)
                          : GoogleFonts.cairo(fontSize: 9.5, color: Colors.black54),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }

  // ── Bottom buttons ────────────────────────────────────────────────────────

  Widget _buildMergeButton() {
    return GestureDetector(
      onTap: () => PdfMergeWorkflow.open(context),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
          boxShadow: [BoxShadow(
              color: Colors.orange.withValues(alpha: 0.1),
              blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text(S.mergePdf,
              style: GoogleFonts.cairo(
                  fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black87)),
          const Spacer(),
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                  colors: [Color(0xFF5C35CC), Color(0xFF8B5CF6)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                boxShadow: [BoxShadow(
                    color: Colors.purple.withValues(alpha: 0.4),
                    blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: const Icon(Icons.merge_rounded, color: Colors.white, size: 28),
            ),
            Positioned(bottom: -4, right: -8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: const Color(0xFFE53935),
                    borderRadius: BorderRadius.circular(8)),
                child: Text('PDF',
                    style: GoogleFonts.roboto(
                        fontSize: 10, fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _buildConversionButton({required String title, required bool isWord}) {
    return GestureDetector(
      onTap: isWord ? null : () => ImageToPdfWorkflow.open(context),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
          boxShadow: [BoxShadow(
              color: Colors.orange.withValues(alpha: 0.1),
              blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text(title,
              style: GoogleFonts.cairo(
                  fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black87)),
          const Spacer(),
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: LinearGradient(
                  colors: isWord
                      ? [const Color(0xFF2A5EBF), const Color(0xFF4A7FE0)]
                      : [const Color(0xFF2196F3), const Color(0xFF42A5F5)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                boxShadow: [BoxShadow(
                    color: Colors.blue.withValues(alpha: 0.4),
                    blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: Icon(
                  isWord ? Icons.article_rounded : Icons.image_rounded,
                  color: Colors.white, size: 28),
            ),
            Positioned(bottom: -4, right: -8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: const Color(0xFFE53935),
                    borderRadius: BorderRadius.circular(8)),
                child: Text('PDF',
                    style: GoogleFonts.roboto(
                        fontSize: 10, fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _buildCvButton() {
    return GestureDetector(
      onTap: () => CvBuilderEntry.open(context),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
          boxShadow: [BoxShadow(
              color: Colors.orange.withValues(alpha: 0.1),
              blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text(S.isAr ? 'إنشاء سيرة ذاتية' : 'Create CV',
              style: GoogleFonts.cairo(
                  fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black87)),
          const Spacer(),
          Stack(clipBehavior: Clip.none, children: [
            Container(
              width: 52, height: 52,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                gradient: const LinearGradient(
                  colors: [Color(0xFF1B3A6B), Color(0xFF2563EB)],
                  begin: Alignment.topLeft, end: Alignment.bottomRight,
                ),
                boxShadow: [BoxShadow(
                    color: Colors.indigo.withValues(alpha: 0.4),
                    blurRadius: 10, offset: const Offset(0, 4))],
              ),
              child: const Icon(Icons.badge_rounded, color: Colors.white, size: 28),
            ),
            Positioned(
              bottom: -4, right: -8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                    color: const Color(0xFFD97706),
                    borderRadius: BorderRadius.circular(8)),
                child: Text('CV',
                    style: GoogleFonts.roboto(
                        fontSize: 10, fontWeight: FontWeight.w800,
                        color: Colors.white)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _buildWordEditorButton() {
    return GestureDetector(
      onTap: () => WordEditorScreen.open(context),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Colors.white.withValues(alpha: 0.5), width: 1.5),
          boxShadow: [BoxShadow(
              color: Colors.orange.withValues(alpha: 0.1),
              blurRadius: 10, offset: const Offset(0, 4))],
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text(S.wordEditor,
              style: GoogleFonts.cairo(
                  fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black87)),
          const Spacer(),
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              gradient: const LinearGradient(
                colors: [Color(0xFF2A5EBF), Color(0xFF4A7FE0)],
                begin: Alignment.topLeft, end: Alignment.bottomRight,
              ),
              boxShadow: [BoxShadow(
                  color: Colors.blue.withValues(alpha: 0.4),
                  blurRadius: 10, offset: const Offset(0, 4))],
            ),
            child: const Icon(Icons.edit_document, color: Colors.white, size: 28),
          ),
        ]),
      ),
    );
  }
}

// ── Google Drive logo ─────────────────────────────────────────────────────────

class _DriveLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawPath(
      Path()..moveTo(0, h)..lineTo(w * 0.35, h)..lineTo(w * 0.175, h * 0.65)..close(),
      Paint()..color = const Color(0xFF0F9D58),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.35, h)..lineTo(w, h)
        ..lineTo(w * 0.65, h * 0.35)..lineTo(w * 0.5, h * 0.65)..close(),
      Paint()..color = const Color(0xFF4285F4),
    );
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.175, h * 0.65)..lineTo(w * 0.35, h)
        ..lineTo(w * 0.5, h * 0.65)..lineTo(w * 0.65, h * 0.35)
        ..lineTo(w * 0.5, 0)..close(),
      Paint()..color = const Color(0xFFFBBC04),
    );
  }

  @override
  bool shouldRepaint(_) => false;
}

// ── Romantic heart painter ────────────────────────────────────────────────────

class _HeartPainter extends CustomPainter {
  final double glow; // 0.0 → 1.0

  const _HeartPainter({required this.glow});

  Path _heartPath(double w, double h) {
    final p = Path();
    p.moveTo(w * 0.5, h * 0.28);
    p.cubicTo(w * 0.5, h * 0.07, w * 0.02, h * 0.07, w * 0.02, h * 0.37);
    p.cubicTo(w * 0.02, h * 0.63, w * 0.5,  h * 0.85, w * 0.5,  h * 0.97);
    p.cubicTo(w * 0.5,  h * 0.85, w * 0.98, h * 0.63, w * 0.98, h * 0.37);
    p.cubicTo(w * 0.98, h * 0.07, w * 0.5,  h * 0.07, w * 0.5,  h * 0.28);
    p.close();
    return p;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = _heartPath(w, h);

    // Outer glow
    if (glow > 0) {
      canvas.drawShadow(
          path, const Color(0xFFFF1744), 10.0 * glow, false);
    }

    // Gradient fill (radial: bright top-left → dark bottom-right)
    final gradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: const [
        Color(0xFFFF8FAB),
        Color(0xFFE91E63),
        Color(0xFFB71C1C),
      ],
      stops: const [0.0, 0.48, 1.0],
    );
    canvas.drawPath(
      path,
      Paint()
        ..shader = gradient.createShader(Rect.fromLTWH(0, 0, w, h))
        ..style   = PaintingStyle.fill,
    );

    // Subtle dark border
    canvas.drawPath(
      path,
      Paint()
        ..color       = const Color(0xFF880E4F).withValues(alpha: 0.35)
        ..style       = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

    // 3-D highlight: soft white ellipse on upper-left lobe
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.31, h * 0.30),
        width:  w * 0.19,
        height: h * 0.14,
      ),
      Paint()
        ..color      = Colors.white.withValues(alpha: 0.42)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
    );
  }

  @override
  bool shouldRepaint(_HeartPainter old) => old.glow != glow;
}

// ── ECG / Heartbeat painter ───────────────────────────────────────────────────

class _EcgPainter extends CustomPainter {
  final double progress;
  final Color  color;

  const _EcgPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color       = color
      ..strokeWidth = 1.8
      ..style       = PaintingStyle.stroke
      ..strokeCap   = StrokeCap.round
      ..strokeJoin  = StrokeJoin.round;

    final w     = size.width;
    final h     = size.height;
    final mid   = h * 0.62;
    final cycle = w * 0.55;
    final shift = progress * cycle;

    final path = Path();
    double x   = -shift;
    bool first = true;

    while (x < w + cycle) {
      if (first) { path.moveTo(x, mid); first = false; }
      path.lineTo(x + cycle * 0.22, mid);
      path.quadraticBezierTo(
          x + cycle * 0.28, mid - h * 0.14, x + cycle * 0.34, mid);
      path.lineTo(x + cycle * 0.39, mid + h * 0.10);
      path.lineTo(x + cycle * 0.44, mid - h * 0.80);
      path.lineTo(x + cycle * 0.51, mid + h * 0.22);
      path.lineTo(x + cycle * 0.56, mid);
      path.quadraticBezierTo(
          x + cycle * 0.68, mid - h * 0.22, x + cycle * 0.78, mid);
      path.lineTo(x + cycle, mid);
      x += cycle;
    }

    canvas.clipRect(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_EcgPainter old) =>
      old.progress != progress || old.color != color;
}
