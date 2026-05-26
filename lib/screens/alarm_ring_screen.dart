import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:syncfusion_flutter_pdfviewer/pdfviewer.dart';
import '../services/alarm_service.dart';

// Closes the alarm screen regardless of whether it is the root route or pushed.
void _dismissAlarmScreen(BuildContext context) {
  final nav = Navigator.of(context);
  if (nav.canPop()) {
    nav.pop();
  } else {
    SystemNavigator.pop(); // root route (cold alarm launch) — exit to home
  }
}

class AlarmRingScreen extends StatefulWidget {
  final AlarmModel alarm;
  const AlarmRingScreen({super.key, required this.alarm});

  @override
  State<AlarmRingScreen> createState() => _AlarmRingScreenState();
}

class _AlarmRingScreenState extends State<AlarmRingScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulse;
  late Animation<double> _scale;
  final AudioPlayer _player = AudioPlayer();
  bool _stopping = false;

  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);

    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 850),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 1.0, end: 1.2).animate(
      CurvedAnimation(parent: _pulse, curve: Curves.easeInOut),
    );

    _startRingtone();
  }

  Future<void> _startRingtone() async {
    try {
      // Alarm audio context bypasses silent/DND mode on Android
      await _player.setAudioContext(AudioContext(
        android: AudioContextAndroid(
          audioMode: AndroidAudioMode.normal,
          contentType: AndroidContentType.sonification,
          usageType: AndroidUsageType.alarm,
          audioFocus: AndroidAudioFocus.gain,
        ),
      ));
      await _player.setReleaseMode(ReleaseMode.loop);
      final path = widget.alarm.ringtonePath;
      if (path == 'default') {
        await _player.play(AssetSource('audio/iphone.mp3'));
      } else if (path.startsWith('asset:')) {
        final name = path.replaceFirst('asset:', '');
        await _player.play(AssetSource('audio/$name.mp3'));
      } else {
        await _player.play(DeviceFileSource(path));
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _player.stop();
    _player.dispose();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    _pulse.dispose();
    super.dispose();
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  Future<void> _stop() async {
    if (_stopping) return;
    setState(() => _stopping = true);
    await _player.stop();
    if (mounted) _dismissAlarmScreen(context);
  }

  Future<void> _showSnoozePicker() async {
    await _player.pause();

    final mins = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _SnoozePicker(),
    );

    if (mins == null) {
      // Cancelled — resume ringing
      await _player.resume();
      return;
    }

    await _player.stop();
    await AlarmService.snooze(widget.alarm.id, minutes: mins);
    if (mounted) _dismissAlarmScreen(context);
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final alarm = widget.alarm;
    final path  = alarm.imagePath;
    final fileExists = path != null && File(path).existsSync();
    final isPdf = fileExists && path.toLowerCase().endsWith('.pdf');

    if (isPdf) return _buildPdfScreen(alarm, path);
    return _buildImageScreen(alarm, fileExists ? path : null);
  }

  // ── PDF ring screen ────────────────────────────────────────────────────────

  Widget _buildPdfScreen(AlarmModel alarm, String pdfPath) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Colors.grey.shade100,
        // ── Top bar ────────────────────────────────────────────────────────
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(72),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFFE8904A), Color(0xFF6B2D00)],
              ),
            ),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(children: [
                  // Pulsing bell
                  ScaleTransition(
                    scale: _scale,
                    child: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.2),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.5), width: 1.5),
                      ),
                      child: const Icon(Icons.alarm_rounded,
                          color: Colors.white, size: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(alarm.displayTime,
                            style: GoogleFonts.cairo(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: Colors.white,
                                height: 1.1)),
                        Text(alarm.label,
                            style: GoogleFonts.cairo(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.85),
                                fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis),
                      ],
                    ),
                  ),
                  // Action buttons inline
                  _SmallActionButton(
                    icon: Icons.snooze_rounded,
                    label: 'تأجيل',
                    onTap: _showSnoozePicker,
                  ),
                  const SizedBox(width: 10),
                  _SmallActionButton(
                    icon: Icons.alarm_off_rounded,
                    label: 'إيقاف',
                    color: Colors.red.shade300,
                    onTap: _stop,
                  ),
                ]),
              ),
            ),
          ),
        ),
        // ── PDF viewer fills remaining screen ──────────────────────────────
        body: SfPdfViewer.file(
          File(pdfPath),
          canShowScrollHead: true,
          canShowScrollStatus: true,
        ),
      ),
    );
  }

  // ── Image / gradient ring screen (original) ────────────────────────────────

  Widget _buildImageScreen(AlarmModel alarm, String? imagePath) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Background
            if (imagePath != null)
              Image.file(
                File(imagePath),
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => _gradientBg(),
              )
            else
              _gradientBg(),

            // Gradient overlay
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0.0, 0.42, 1.0],
                  colors: [
                    Colors.black.withValues(alpha: 0.35),
                    Colors.black.withValues(alpha: 0.22),
                    Colors.black.withValues(alpha: 0.78),
                  ],
                ),
              ),
            ),

            // Content
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // Pulsing bell
                  ScaleTransition(
                    scale: _scale,
                    child: Container(
                      width: 90, height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withValues(alpha: 0.15),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.5),
                          width: 2,
                        ),
                      ),
                      child: const Icon(Icons.alarm_rounded,
                          color: Colors.white, size: 50),
                    ),
                  ),
                  const SizedBox(height: 22),

                  // Time
                  Text(
                    alarm.displayTime,
                    style: GoogleFonts.cairo(
                      fontSize: 90,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      height: 1.0,
                      shadows: [
                        Shadow(
                          color: Colors.black.withValues(alpha: 0.45),
                          blurRadius: 18,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Label
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      alarm.label,
                      style: GoogleFonts.cairo(
                        fontSize: 26,
                        fontWeight: FontWeight.w700,
                        color: Colors.white.withValues(alpha: 0.95),
                        shadows: [
                          Shadow(
                              color: Colors.black.withValues(alpha: 0.4),
                              blurRadius: 10),
                        ],
                      ),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),

                  if (alarm.reminderMins > 0) ...[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.4)),
                      ),
                      child: Text(
                        alarm.reminderLabel,
                        style: GoogleFonts.cairo(
                            fontSize: 13,
                            color: Colors.white,
                            fontWeight: FontWeight.w600),
                      ),
                    ),
                  ],

                  const Spacer(flex: 3),

                  // ── Action buttons ────────────────────────────────────
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _SnoozeButton(onTap: _showSnoozePicker),
                      const SizedBox(width: 40),
                      _StopButton(onTap: _stop),
                    ],
                  ),
                  const SizedBox(height: 12),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 90,
                        child: Text('تأجيل',
                            style: GoogleFonts.cairo(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.7)),
                            textAlign: TextAlign.center),
                      ),
                      const SizedBox(width: 40),
                      SizedBox(
                        width: 90,
                        child: Text('إيقاف',
                            style: GoogleFonts.cairo(
                                fontSize: 13,
                                color: Colors.white.withValues(alpha: 0.7)),
                            textAlign: TextAlign.center),
                      ),
                    ],
                  ),
                  const SizedBox(height: 36),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _gradientBg() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE8904A), Color(0xFF6B2D00)],
          ),
        ),
      );
}

// ── Stop button (white circle + ripple) ───────────────────────────────────────

class _StopButton extends StatefulWidget {
  final VoidCallback onTap;
  const _StopButton({required this.onTap});

  @override
  State<_StopButton> createState() => _StopButtonState();
}

class _StopButtonState extends State<_StopButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _ripple;

  @override
  void initState() {
    super.initState();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _ripple,
        builder: (_, child) =>
            CustomPaint(painter: _RipplePainter(_ripple.value), child: child),
        child: Container(
          width: 90, height: 90,
          decoration: BoxDecoration(
            color: Colors.white,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                  color: Colors.white.withValues(alpha: 0.3),
                  blurRadius: 24,
                  spreadRadius: 4),
            ],
          ),
          child: const Icon(Icons.alarm_off_rounded,
              color: Color(0xFFE8904A), size: 42),
        ),
      ),
    );
  }
}

// ── Snooze button (orange circle) ─────────────────────────────────────────────

class _SnoozeButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SnoozeButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 90, height: 90,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Colors.white.withValues(alpha: 0.18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.55), width: 2),
        ),
        child: const Icon(Icons.snooze_rounded, color: Colors.white, size: 42),
      ),
    );
  }
}

// ── Snooze duration picker sheet ──────────────────────────────────────────────

class _SnoozePicker extends StatelessWidget {
  const _SnoozePicker();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 40, height: 4,
          decoration: BoxDecoration(
            color: Colors.grey.shade300,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(height: 16),
        Text('تأجيل المنبه',
            style: GoogleFonts.cairo(
                fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: [
            _snoozeChip(context, 5,  '٥ دقائق'),
            _snoozeChip(context, 10, '١٠ دقائق'),
            _snoozeChip(context, 15, '١٥ دقائق'),
          ],
        ),
        const SizedBox(height: 16),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text('إلغاء',
              style: GoogleFonts.cairo(
                  color: Colors.black54, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }

  Widget _snoozeChip(BuildContext context, int mins, String label) {
    return GestureDetector(
      onTap: () => Navigator.pop(context, mins),
      child: Container(
        width: 96, height: 80,
        decoration: BoxDecoration(
          color: const Color(0xFFF5C88A).withValues(alpha: 0.4),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFFE8904A).withValues(alpha: 0.5)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.snooze_rounded,
                color: Color(0xFFE8904A), size: 28),
            const SizedBox(height: 4),
            Text(label,
                style: GoogleFonts.cairo(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFFE8904A))),
          ],
        ),
      ),
    );
  }
}

// ── Small action button (used in PDF top bar) ─────────────────────────────────

class _SmallActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  const _SmallActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = color ?? Colors.white.withValues(alpha: 0.85);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, color: c, size: 22),
          const SizedBox(height: 2),
          Text(label,
              style: GoogleFonts.cairo(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: c)),
        ]),
      ),
    );
  }
}

// ── Ripple painter ────────────────────────────────────────────────────────────

class _RipplePainter extends CustomPainter {
  final double progress;
  const _RipplePainter(this.progress);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final base = size.width / 2;
    for (var i = 0; i < 3; i++) {
      final t = ((progress + i / 3) % 1.0);
      final paint = Paint()
        ..color = Colors.white.withValues(alpha: (1 - t) * 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2;
      canvas.drawCircle(center, base + t * base * 1.5, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter old) => old.progress != progress;
}
