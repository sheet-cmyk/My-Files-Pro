import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:android_intent_plus/android_intent.dart';
import 'pdf_editor_screen.dart';
import 'settings_overlay.dart';
import '../l10n/strings.dart';
import '../services/cloud_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late AnimationController _ecgController;
  late List<Animation<double>> _cardAnimations;

  static const _channel = MethodChannel('com.example.file_manager_app/storage');

  double _totalGB = 0;
  double _freeGB = 0;
  double _usedPercent = 0;
  bool _isLoading = true;
  bool _hasError = false;

  int _imageCount = 0;
  int _docCount = 0;
  bool _isMediaLoading = true;
  bool _hasMediaError = false;

  double _cloudUsedGB = 0;
  double _cloudTotalGB = 15.0;
  bool _isCloudLoading = false;

  OverlayEntry? _settingsEntry;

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
    _cardAnimations = List.generate(5, (i) {
      return Tween<double>(begin: 0, end: 1).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(i * 0.12, 0.6 + i * 0.08, curve: Curves.easeOutBack),
        ),
      );
    });
    _loadAll();
  }

  Future<void> _loadAll() async {
    await _loadStorage();
    await _loadMediaCounts();
    await _loadCloudQuota();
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

  Future<void> _loadStorage() async {
    setState(() {
      _isLoading = true;
      _hasError  = false;
    });
    try {
      final Map result     = await _channel.invokeMethod('getStorageInfo');
      final double total   = result['totalBytes'] as double;
      final double free    = result['freeBytes']  as double;
      final double used    = result['usedBytes']  as double;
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

  Future<void> _loadMediaCounts() async {
    setState(() { _isMediaLoading = true; _hasMediaError = false; });
    final status       = await Permission.storage.request();
    final imagesStatus = await Permission.photos.request();
    if (!status.isGranted && !imagesStatus.isGranted) {
      setState(() { _isMediaLoading = false; _hasMediaError = true; });
      return;
    }
    try {
      final Map result = await _channel.invokeMethod('getMediaCounts');
      setState(() {
        _imageCount    = (result['imageCount'] as int?) ?? 0;
        _docCount      = (result['docCount']   as int?) ?? 0;
        _isMediaLoading = false;
      });
    } catch (_) {
      setState(() { _isMediaLoading = false; _hasMediaError = true; });
    }
  }

  String _fmt(double gb) =>
      gb >= 1 ? '${gb.toStringAsFixed(1)} GB' : '${(gb * 1024).toStringAsFixed(0)} MB';

  String _fmtCount(int count) =>
      count >= 1000 ? '${(count / 1000).toStringAsFixed(1)}K' : '$count';

  void _openSettings() {
    if (_settingsEntry != null) return;
    _settingsEntry = OverlayEntry(
      builder: (_) => SettingsOverlay(
        onClose: () { _settingsEntry?.remove(); _settingsEntry = null; },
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
    super.dispose();
  }

  // ── Open Google Drive app; fall back to Play Store ────────────────────────
  Future<void> _openGoogleDrive() async {
    const package      = 'com.google.android.apps.docs';
    const playStoreUri = 'https://play.google.com/store/apps/details?id=$package';
    try {
      const intent = AndroidIntent(
        action: 'android.intent.action.MAIN',
        package: package,
        flags: [0x10200000], // NEW_TASK | RESET_TASK_IF_NEEDED
      );
      await intent.launch();
    } catch (_) {
      await launchUrl(Uri.parse(playStoreUri), mode: LaunchMode.externalApplication);
    }
  }

  // ── Open MEGA page on Google Play directly ────────────────────────────────
  Future<void> _openMega() async {
    const package = 'mega.privacy.android.app';
    await launchUrl(
      Uri.parse('https://play.google.com/store/apps/details?id=$package'),
      mode: LaunchMode.externalApplication,
    );
  }

  // ── Cards data ────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> get _cards => [
    {
      'title'    : S.cloudStorage,
      'subtitle' : _isCloudLoading
          ? S.loading
          : '${_fmt(_cloudUsedGB)} ${S.of} ${_fmt(_cloudTotalGB)}',
      'percent'  : (_cloudUsedGB / _cloudTotalGB).clamp(0.0, 1.0),
      'emoji'    : '',
      'isDrive'  : true,
      'isMega'   : false,
      'isStorage': false,
      'isCloud'  : true,
      'isMedia'  : false,
      'onTap'    : _openGoogleDrive,
    },
    {
      'title'    : 'MEGA',
      'subtitle' : S.isAr ? 'تخزين سحابي مجاني' : 'Free Cloud Storage',
      'percent'  : 0.0,
      'emoji'    : '',
      'isDrive'  : false,
      'isMega'   : true,
      'isStorage': false,
      'isCloud'  : false,
      'isMedia'  : false,
      'onTap'    : _openMega,
    },
    {
      'title'    : S.internalStorage,
      'subtitle' : _isLoading
          ? S.loading
          : _hasError
              ? S.failedRead
              : '${_fmt(_freeGB)} ${S.available} ${S.of} ${_fmt(_totalGB)}',
      'percent'  : _usedPercent,
      'emoji'    : '🗄️',
      'isDrive'  : false,
      'isMega'   : false,
      'isStorage': true,
      'isCloud'  : false,
      'isMedia'  : false,
      'onTap'    : null,
    },
    {
      'title'    : S.alertCard,
      'subtitle' : '239',
      'percent'  : 0.12,
      'emoji'    : '🔔',
      'isDrive'  : false,
      'isMega'   : false,
      'isStorage': false,
      'isCloud'  : false,
      'isMedia'  : false,
      'onTap'    : null,
    },
    {
      'title'    : S.photosDocuments,
      'subtitle' : _isMediaLoading
          ? S.loading
          : _hasMediaError
              ? S.failedRead
              : '${_fmtCount(_imageCount)} ${S.imagesUnit} • ${_fmtCount(_docCount)} ${S.documentsUnit}',
      'percent'  : _isLoading || _isMediaLoading
          ? 0.0
          : ((_imageCount + _docCount) / 10000).clamp(0.0, 1.0),
      'emoji'    : '📸',
      'isDrive'  : false,
      'isMega'   : false,
      'isStorage': false,
      'isCloud'  : false,
      'isMedia'  : true,
      'onTap'    : null,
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
                _buildConversionButton(title: S.wordToPdf, isWord: true),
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
        Container(
          width: 50, height: 50,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
              colors: [Color(0xFF7B4FDB), Color(0xFF4A90D9)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: const Icon(Icons.person_rounded, color: Colors.white, size: 28),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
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
          ],
        ),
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

  Widget _buildDriveIcon() => CustomPaint(
        size: const Size(36, 32),
        painter: _DriveLogoPainter(),
      );

  Widget _buildMegaIcon() => Container(
        width: 36, height: 36,
        decoration: const BoxDecoration(
          color: Color(0xFFD90007),
          shape: BoxShape.circle,
        ),
        child: const Center(
          child: Text('M',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  height: 1.0)),
        ),
      );

  Widget _buildEcgBar(Color color) => AnimatedBuilder(
        animation: _ecgController,
        builder: (_, __) => SizedBox(
          height: 22,
          child: ClipRect(
            child: CustomPaint(
              painter: _EcgPainter(progress: _ecgController.value, color: color),
            ),
          ),
        ),
      );

  // ── Card ──────────────────────────────────────────────────────────────────

  Widget _buildCard(Map<String, dynamic> card) {
    final percent   = card['percent']   as double;
    final isStorage = card['isStorage'] as bool;
    final isMedia   = card['isMedia']   as bool? ?? false;
    final isCloud   = card['isCloud']   as bool? ?? false;
    final isDrive   = card['isDrive']   as bool? ?? false;
    final isMega    = card['isMega']    as bool? ?? false;
    final percentInt = (percent * 100).toInt();

    final isLoading = (isStorage && _isLoading) ||
        (isMedia && _isMediaLoading) ||
        (isCloud && _isCloudLoading);
    final hasError = (isStorage && _hasError) || (isMedia && _hasMediaError);

    final VoidCallback? onTap = (card['onTap'] as VoidCallback?) ??
        (isMedia && _hasMediaError ? _loadMediaCounts : null);

    final ecgColor = isCloud
        ? const Color(0xFF26A69A)
        : const Color(0xFF4A90D9);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 132,
        decoration: BoxDecoration(
          color: const Color(0xFFF0A86B).withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: Colors.white.withValues(alpha: 0.6), width: 1.5),
          boxShadow: [BoxShadow(
              color: Colors.orange.withValues(alpha: 0.15),
              blurRadius: 12, offset: const Offset(0, 6))],
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // Icon circle
              Container(
                width: 62, height: 62,
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.5),
                    shape: BoxShape.circle),
                child: Center(
                  child: isLoading
                      ? const SizedBox(
                          width: 24, height: 24,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.5, color: Color(0xFFE8904A)))
                      : hasError
                          ? const Icon(Icons.error_outline_rounded,
                              color: Colors.orange, size: 26)
                          : isDrive
                              ? _buildDriveIcon()
                              : isMega
                                  ? _buildMegaIcon()
                                  : Text(card['emoji'] as String,
                                      style: const TextStyle(fontSize: 28)),
                ),
              ),
              const SizedBox(height: 6),

              // Percentage badge
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: (isStorage || isCloud) && percent > 0.85
                      ? Colors.red.withValues(alpha: 0.8)
                      : Colors.white.withValues(alpha: 0.7),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  isLoading ? '...'
                      : hasError ? '!'
                      : isMedia  ? _fmtCount(_imageCount + _docCount)
                      : isMega   ? 'MEGA'
                      : '$percentInt%',
                  style: GoogleFonts.cairo(
                      fontSize: 13, fontWeight: FontWeight.w800,
                      color: (isStorage || isCloud) && percent > 0.85
                          ? Colors.white : Colors.black87),
                ),
              ),
              const SizedBox(height: 4),

              // ECG animated bar — only for storage / cloud cards
              if (!isLoading && (isStorage || isCloud)) ...[
                _buildEcgBar(ecgColor),
                const SizedBox(height: 2),
              ],

              // Title
              Text(card['title'] as String,
                  style: GoogleFonts.cairo(
                      fontSize: 12, fontWeight: FontWeight.w700, color: Colors.black87),
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),

              // Subtitle
              Text(card['subtitle'] as String,
                  style: GoogleFonts.cairo(fontSize: 9.5, color: Colors.black54),
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
      ),
    );
  }

  // ── Bottom action buttons ─────────────────────────────────────────────────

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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(S.mergePdf,
                style: GoogleFonts.cairo(
                    fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black87)),
            const Spacer(),
            Stack(
              clipBehavior: Clip.none,
              children: [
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
                Positioned(
                  bottom: -4, right: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: const Color(0xFFE53935),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text('PDF',
                        style: GoogleFonts.roboto(
                            fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ],
        ),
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
        child: Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(title,
                style: GoogleFonts.cairo(
                    fontSize: 17, fontWeight: FontWeight.w700, color: Colors.black87)),
            const Spacer(),
            Stack(
              clipBehavior: Clip.none,
              children: [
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
                Positioned(
                  bottom: -4, right: -8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: const Color(0xFFE53935),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text('PDF',
                        style: GoogleFonts.roboto(
                            fontSize: 10, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ── Google Drive logo painter ─────────────────────────────────────────────────

class _DriveLogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final green = Paint()..color = const Color(0xFF0F9D58);
    canvas.drawPath(
      Path()
        ..moveTo(0, h)
        ..lineTo(w * 0.35, h)
        ..lineTo(w * 0.175, h * 0.65)
        ..close(),
      green,
    );

    final blue = Paint()..color = const Color(0xFF4285F4);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.35, h)
        ..lineTo(w, h)
        ..lineTo(w * 0.65, h * 0.35)
        ..lineTo(w * 0.5, h * 0.65)
        ..close(),
      blue,
    );

    final yellow = Paint()..color = const Color(0xFFFBBC04);
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.175, h * 0.65)
        ..lineTo(w * 0.35, h)
        ..lineTo(w * 0.5, h * 0.65)
        ..lineTo(w * 0.65, h * 0.35)
        ..lineTo(w * 0.5, 0)
        ..close(),
      yellow,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}

// ── ECG / Heartbeat line painter ──────────────────────────────────────────────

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

      // Flat lead-in
      path.lineTo(x + cycle * 0.22, mid);
      // P wave (small bump)
      path.quadraticBezierTo(
          x + cycle * 0.28, mid - h * 0.14,
          x + cycle * 0.34, mid);
      // Q dip
      path.lineTo(x + cycle * 0.39, mid + h * 0.10);
      // R spike (tall)
      path.lineTo(x + cycle * 0.44, mid - h * 0.80);
      // S dip
      path.lineTo(x + cycle * 0.51, mid + h * 0.22);
      // Return to baseline
      path.lineTo(x + cycle * 0.56, mid);
      // T wave (smooth)
      path.quadraticBezierTo(
          x + cycle * 0.68, mid - h * 0.22,
          x + cycle * 0.78, mid);
      // Flat to next cycle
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
