import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/locale_service.dart';
import '../services/biometric_service.dart';
import '../l10n/strings.dart';
import '../widgets/animated_alarm_clock.dart';

// ─── Public entry point ───────────────────────────────────────────────────────

class SettingsOverlay extends StatefulWidget {
  final VoidCallback onClose;
  final ValueChanged<int>? onClockStyleChanged;
  const SettingsOverlay({super.key, required this.onClose, this.onClockStyleChanged});

  @override
  State<SettingsOverlay> createState() => _SettingsOverlayState();
}

class _SettingsOverlayState extends State<SettingsOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<Offset> _slide;
  late final Animation<double> _backdropFade;
  late final Animation<double> _contentFade;

  bool _lockBusy = false;
  int  _clockStyle = 0;

  @override
  void initState() {
    super.initState();
    _loadClockStyle();

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );

    _slide = Tween(begin: const Offset(0, -1), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0, 0.75, curve: Curves.easeOutBack),
      ),
    );

    _backdropFade = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.1, 0.55, curve: Curves.easeIn),
      ),
    );

    _contentFade = Tween(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _ctrl,
        curve: const Interval(0.55, 1.0, curve: Curves.easeOut),
      ),
    );

    _ctrl.forward();
    LocaleService.notifier.addListener(_rebuild);
    BiometricService.enabledNotifier.addListener(_rebuild);
  }

  @override
  void dispose() {
    LocaleService.notifier.removeListener(_rebuild);
    BiometricService.enabledNotifier.removeListener(_rebuild);
    _ctrl.dispose();
    super.dispose();
  }

  void _rebuild() => setState(() {});

  Future<void> _close() async {
    await _ctrl.reverse();
    widget.onClose();
  }

  Future<void> _toggleLock(bool enable) async {
    if (_lockBusy) return;
    if (enable) {
      final available = await BiometricService.isAvailable();
      if (!mounted) return;
      if (!available) {
        _showSnack(S.biometricUnavailable);
        return;
      }
      setState(() => _lockBusy = true);
      final ok = await BiometricService.authenticate(reason: S.biometricAuthReason);
      if (!mounted) return;
      setState(() => _lockBusy = false);
      if (ok) {
        await BiometricService.setEnabled(true);
      } else {
        _showSnack(S.authFailed);
      }
    } else {
      await BiometricService.setEnabled(false);
    }
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg, style: GoogleFonts.cairo()),
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _loadClockStyle() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _clockStyle = prefs.getInt('alarm_clock_style') ?? 0);
  }

  Future<void> _selectClockStyle(int style) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('alarm_clock_style', style);
    if (mounted) setState(() => _clockStyle = style);
    widget.onClockStyleChanged?.call(style);
  }

  Widget _buildAlarmStyleRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header row with pointing fingers on both sides
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('👈', style: TextStyle(fontSize: 15)),
              const SizedBox(width: 8),
              Text(
                S.isAr ? 'اختار أيقونة المنبه' : S.isDe ? 'Alarm-Symbol wählen' : 'Pick Alarm Icon',
                style: GoogleFonts.cairo(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              const Text('👉', style: TextStyle(fontSize: 15)),
            ],
          ),
          const SizedBox(height: 12),
          // Instant-select icon strip
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: List.generate(kAlarmClockImages.length, (i) {
              final selected = _clockStyle == i;
              return GestureDetector(
                onTap: () => _selectClockStyle(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  width: 48, height: 48,
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFFE8904A)
                          : Colors.white.withValues(alpha: 0.2),
                      width: selected ? 2.5 : 1.5,
                    ),
                    color: selected
                        ? const Color(0xFFE8904A).withValues(alpha: 0.18)
                        : Colors.white.withValues(alpha: 0.05),
                    boxShadow: selected
                        ? [BoxShadow(
                            color: const Color(0xFFE8904A).withValues(alpha: 0.35),
                            blurRadius: 8, spreadRadius: 1,
                          )]
                        : null,
                  ),
                  child: Image.asset(
                    kAlarmClockImages[i],
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => Icon(
                      Icons.alarm_rounded,
                      color: selected ? const Color(0xFFE8904A) : Colors.white54,
                      size: 22,
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Material(
        color: Colors.transparent,
        child: Stack(children: [
          // ── Backdrop ─────────────────────────────────────────────────────
          AnimatedBuilder(
            animation: _backdropFade,
            builder: (_, __) => GestureDetector(
              onTap: _close,
              child: Container(
                color: Colors.black.withValues(alpha: _backdropFade.value * 0.45),
              ),
            ),
          ),

          // ── Curtain panel ─────────────────────────────────────────────────
          SlideTransition(
            position: _slide,
            child: ClipPath(
              clipper: _CurtainClipper(),
              child: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [Color(0xFF1B1060), Color(0xFF0C2F6A)],
                  ),
                ),
                child: SafeArea(
                  bottom: false,
                  child: FadeTransition(
                    opacity: _contentFade,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 70),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(),
                          const SizedBox(height: 18),
                          _buildLanguageRow(),
                          const SizedBox(height: 12),
                          _buildLockRow(),
                          const SizedBox(height: 12),
                          _buildAlarmStyleRow(),
                          const SizedBox(height: 12),
                          _buildAboutRow(),
                          const SizedBox(height: 12),
                          _buildPrivacyRow(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  // ─── Header ───────────────────────────────────────────────────────────────

  Widget _buildHeader() {
    return Row(children: [
      GestureDetector(
        onTap: _close,
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.close_rounded, color: Colors.white, size: 20),
        ),
      ),
      const Spacer(),
      Column(crossAxisAlignment: CrossAxisAlignment.center, children: [
        Text(S.settings,
            style: GoogleFonts.cairo(
                color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800)),
        Container(
          width: 40,
          height: 3,
          decoration: BoxDecoration(
            color: const Color(0xFFE8904A),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ]),
      const SizedBox(width: 38),
    ]);
  }

  // ─── Language ─────────────────────────────────────────────────────────────

  Widget _buildLanguageRow() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.13), width: 1),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(S.language,
                  style: GoogleFonts.cairo(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w700)),
              const SizedBox(width: 10),
              const Text('🌐', style: TextStyle(fontSize: 20)),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              Expanded(child: _LangTab('العربية', S.isAr,
                  () => LocaleService.setLocale('ar'))),
              Expanded(child: _LangTab('English', !S.isAr && !S.isDe,
                  () => LocaleService.setLocale('en'))),
              Expanded(child: _LangTab('Deutsch', S.isDe,
                  () => LocaleService.setLocale('de'))),
            ]),
          ),
        ],
      ),
    );
  }

  // ─── App Lock ─────────────────────────────────────────────────────────────

  Widget _buildLockRow() {
    final enabled = BiometricService.isEnabled;
    return _Card(
      icon: '🔐',
      title: S.biometricLock,
      child: _lockBusy
          ? const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(
                  strokeWidth: 2.5, color: Color(0xFFE8904A)),
            )
          : GestureDetector(
              onTap: () => _toggleLock(!enabled),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
                width: 52,
                height: 28,
                decoration: BoxDecoration(
                  color: enabled
                      ? const Color(0xFFE8904A)
                      : Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: enabled
                        ? Colors.transparent
                        : Colors.white.withValues(alpha: 0.3),
                    width: 1,
                  ),
                ),
                child: AnimatedAlign(
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeInOut,
                  alignment: enabled
                      ? Alignment.centerRight
                      : Alignment.centerLeft,
                  child: Container(
                    width: 22,
                    height: 22,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                  ),
                ),
              ),
            ),
    );
  }

  // ─── Privacy Policy ───────────────────────────────────────────────────────

  Widget _buildPrivacyRow() {
    return GestureDetector(
      onTap: () => launchUrl(
        Uri.parse('https://www.freeprivacypolicy.com/live/cd797a82-12d4-42f3-81b2-060ce4a25544'),
        mode: LaunchMode.externalApplication,
      ),
      child: _Card(
        icon: '🔒',
        title: S.privacyPolicy,
        child: const Icon(Icons.open_in_new_rounded, color: Colors.white54, size: 20),
      ),
    );
  }

  // ─── About ────────────────────────────────────────────────────────────────

  Widget _buildAboutRow() {
    return _Card(
      icon: 'ℹ️',
      title: S.about,
      child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text(S.appName,
            style: GoogleFonts.cairo(
                color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600)),
        Text(S.versionLabel,
            style: GoogleFonts.cairo(color: Colors.white38, fontSize: 11)),
      ]),
    );
  }
}

// ─── Curtain wave clipper ─────────────────────────────────────────────────────

class _CurtainClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    return Path()
      ..moveTo(0, 0)
      ..lineTo(0, size.height - 32)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 24,
        size.width,
        size.height - 32,
      )
      ..lineTo(size.width, 0)
      ..close();
  }

  @override
  bool shouldReclip(_) => false;
}

// ─── Setting card ─────────────────────────────────────────────────────────────

class _Card extends StatelessWidget {
  final String icon;
  final String title;
  final Widget child;

  const _Card({required this.icon, required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(18),
        border:
            Border.all(color: Colors.white.withValues(alpha: 0.13), width: 1),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          child,
          Row(mainAxisSize: MainAxisSize.min, children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 10),
            Text(title,
                style: GoogleFonts.cairo(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700)),
          ]),
        ],
      ),
    );
  }
}

// ─── Language tab ─────────────────────────────────────────────────────────────

class _LangTab extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LangTab(this.label, this.selected, this.onTap);

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFE8904A) : Colors.transparent,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: GoogleFonts.cairo(
            color: selected ? Colors.white : Colors.white54,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
