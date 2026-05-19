import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/biometric_service.dart';
import '../l10n/strings.dart';

class AppLockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;
  const AppLockScreen({super.key, required this.onUnlocked});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen>
    with TickerProviderStateMixin, LocaleAware<AppLockScreen> {
  late final AnimationController _pulseCtrl;
  late final Animation<double> _pulseAnim;
  late final AnimationController _fadeCtrl;
  late final Animation<double> _fadeAnim;
  late final AnimationController _ringCtrl;
  late final Animation<double> _ringAnim;

  bool _failed = false;
  bool _busy = false;
  bool _unavailable = false;

  @override
  void initState() {
    super.initState();

    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _pulseAnim = Tween(begin: 1.0, end: 1.12).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );

    _ringCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
    _ringAnim = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ringCtrl, curve: Curves.linear),
    );

    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _fadeAnim = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut),
    );
    _fadeCtrl.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) => _authenticate());
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _ringCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  Future<void> _authenticate() async {
    if (_busy) return;
    setState(() { _busy = true; _failed = false; });

    final available = await BiometricService.isAvailable();
    if (!mounted) return;

    if (!available) {
      setState(() { _unavailable = true; _busy = false; });
      return;
    }

    final ok = await BiometricService.authenticate(
      reason: S.biometricAuthReason,
    );
    if (!mounted) return;

    if (ok) {
      _pulseCtrl.stop();
      _ringCtrl.stop();
      await _fadeCtrl.reverse();
      widget.onUnlocked();
    } else {
      setState(() { _failed = true; _busy = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = const Color(0xFFE8904A);
    final errorColor = Colors.red.shade400;
    final activeColor = _failed ? errorColor : accent;

    return FadeTransition(
      opacity: _fadeAnim,
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF0E0B3D), Color(0xFF0A2459)],
            ),
          ),
          child: SafeArea(
            child: Column(children: [
              // ── Top: App identity ─────────────────────────────────────────
              const SizedBox(height: 48),
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.5),
                      blurRadius: 24,
                      spreadRadius: 4,
                    ),
                  ],
                ),
                child: const Icon(Icons.folder_special_rounded,
                    color: Colors.white, size: 38),
              ),
              const SizedBox(height: 16),
              Text(
                S.appName,
                style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                ),
              ),
              Text(
                S.lockSubtitle,
                style: GoogleFonts.cairo(
                  color: Colors.white38,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),

              const Spacer(),

              // ── Center: Animated biometric ring ───────────────────────────
              Stack(alignment: Alignment.center, children: [
                // Rotating ring
                if (_busy && !_unavailable)
                  AnimatedBuilder(
                    animation: _ringAnim,
                    builder: (_, child) => Transform.rotate(
                      angle: _ringAnim.value * 6.28,
                      child: child,
                    ),
                    child: SizedBox(
                      width: 140,
                      height: 140,
                      child: CustomPaint(painter: _RingPainter(accent)),
                    ),
                  ),

                // Pulsing icon container
                AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, child) => Transform.scale(
                    scale: _busy && !_unavailable ? _pulseAnim.value : 1.0,
                    child: child,
                  ),
                  child: Container(
                    width: 110,
                    height: 110,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: activeColor.withValues(alpha: 0.12),
                      border: Border.all(color: activeColor, width: 2),
                    ),
                    child: Icon(
                      _unavailable
                          ? Icons.lock_outline_rounded
                          : Icons.fingerprint_rounded,
                      color: activeColor,
                      size: 58,
                    ),
                  ),
                ),
              ]),

              const SizedBox(height: 28),

              // Status text
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 300),
                child: Text(
                  _unavailable
                      ? S.biometricUnavailable
                      : _failed
                          ? S.authFailed
                          : S.biometricHint,
                  key: ValueKey('$_unavailable$_failed'),
                  style: GoogleFonts.cairo(
                    color: _failed ? errorColor : Colors.white60,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 36),

              // Unlock / retry button
              AnimatedOpacity(
                opacity: (!_busy || _failed || _unavailable) ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 250),
                child: GestureDetector(
                  onTap: _busy ? null : _authenticate,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 44, vertical: 15),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          accent,
                          accent.withValues(alpha: 0.75),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withValues(alpha: 0.45),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      S.unlockApp,
                      style: GoogleFonts.cairo(
                        color: Colors.white,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),

              const Spacer(),
              const SizedBox(height: 24),
            ]),
          ),
        ),
      ),
    );
  }
}

// ── Rotating arc ring painter ─────────────────────────────────────────────────

class _RingPainter extends CustomPainter {
  final Color color;
  const _RingPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.55)
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromLTWH(0, 0, size.width, size.height),
      -1.57,
      4.5,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_) => false;
}
