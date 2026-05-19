import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/strings.dart';
import '../services/mega_service.dart';

class MegaLoginScreen extends StatefulWidget {
  /// Called after successful login
  final VoidCallback? onLoggedIn;
  const MegaLoginScreen({super.key, this.onLoggedIn});

  @override
  State<MegaLoginScreen> createState() => _MegaLoginScreenState();
}

class _MegaLoginScreenState extends State<MegaLoginScreen> with LocaleAware<MegaLoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl  = TextEditingController();
  bool _loading    = false;
  bool _obscure    = true;
  String? _error;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    final email = _emailCtrl.text.trim();
    final pass  = _passCtrl.text;
    if (email.isEmpty || pass.isEmpty) {
      setState(() => _error = S.isAr ? 'يرجى إدخال البريد وكلمة المرور' : 'Enter email and password');
      return;
    }

    setState(() { _loading = true; _error = null; });

    final result = await MegaService.instance.login(email, pass);

    if (!mounted) return;
    setState(() => _loading = false);

    if (result.success) {
      widget.onLoggedIn?.call();
      if (mounted) Navigator.of(context).pop(true);
    } else {
      setState(() => _error = result.error ?? (S.isAr ? 'فشل تسجيل الدخول' : 'Login failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5C88A),
        appBar: AppBar(
          backgroundColor: const Color(0xFFD90007),
          foregroundColor: Colors.white,
          title: Row(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 28, height: 28,
              decoration: const BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle),
              child: const Center(
                child: Text('M',
                    style: TextStyle(
                        color: Color(0xFFD90007),
                        fontWeight: FontWeight.w900,
                        fontSize: 18,
                        height: 1.0)),
              ),
            ),
            const SizedBox(width: 8),
            Text(S.isAr ? 'تسجيل دخول MEGA' : 'Sign in to MEGA',
                style: GoogleFonts.cairo(fontWeight: FontWeight.w800)),
          ]),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 24),

              // Icon
              Center(
                child: Container(
                  width: 80, height: 80,
                  decoration: const BoxDecoration(
                      color: Color(0xFFD90007), shape: BoxShape.circle),
                  child: const Center(
                    child: Text('M',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 48,
                            height: 1.0)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                S.isAr ? 'ملفاتك تُرفع مباشرة إلى حسابك في MEGA' : 'Files upload directly to your MEGA account',
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(fontSize: 13, color: Colors.black54),
              ),
              const SizedBox(height: 32),

              // Email
              _field(
                controller: _emailCtrl,
                hint: S.isAr ? 'البريد الإلكتروني' : 'Email',
                icon: Icons.email_outlined,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 14),

              // Password
              _field(
                controller: _passCtrl,
                hint: S.isAr ? 'كلمة المرور' : 'Password',
                icon: Icons.lock_outline_rounded,
                obscure: _obscure,
                suffix: IconButton(
                  icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded,
                      size: 20, color: Colors.black38),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              const SizedBox(height: 8),

              // Error
              if (_error != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                      color: Colors.red.shade50,
                      borderRadius: BorderRadius.circular(10)),
                  child: Text(_error!,
                      style: GoogleFonts.cairo(
                          fontSize: 12, color: Colors.red.shade700)),
                ),
              const SizedBox(height: 24),

              // Button
              ElevatedButton(
                onPressed: _loading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFD90007),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                ),
                child: _loading
                    ? const SizedBox(
                        width: 22, height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5))
                    : Text(S.isAr ? 'دخول' : 'Sign In',
                        style: GoogleFonts.cairo(
                            fontSize: 16, fontWeight: FontWeight.w800)),
              ),

              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => launchUrl(
                  Uri.parse('https://mega.io/register'),
                  mode: LaunchMode.externalApplication,
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFD90007),
                  side: const BorderSide(color: Color(0xFFD90007), width: 1.5),
                  minimumSize: const Size(double.infinity, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: Text(
                  S.isAr ? 'إنشاء حساب مجاناً' : 'Create free account',
                  style: GoogleFonts.cairo(
                      fontSize: 16, fontWeight: FontWeight.w700),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                S.isAr
                    ? 'سيتم فتح موقع MEGA في المتصفح'
                    : 'Opens MEGA website in your browser',
                textAlign: TextAlign.center,
                style: GoogleFonts.cairo(fontSize: 11, color: Colors.black38),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    TextInputType? keyboardType,
    bool obscure = false,
    Widget? suffix,
  }) =>
      TextField(
        controller: controller,
        textDirection: TextDirection.ltr,
        obscureText: obscure,
        keyboardType: keyboardType,
        style: GoogleFonts.cairo(fontSize: 15),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: GoogleFonts.cairo(color: Colors.black38),
          prefixIcon: Icon(icon, color: Colors.black38, size: 20),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white.withValues(alpha: 0.85),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide.none,
          ),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        ),
      );
}

// ── Storage banner widget (embed anywhere) ────────────────────────────────────

class MegaStorageBanner extends StatefulWidget {
  const MegaStorageBanner({super.key});
  @override
  State<MegaStorageBanner> createState() => _MegaStorageBannerState();
}

class _MegaStorageBannerState extends State<MegaStorageBanner> {
  MegaStorageInfo? _info;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final info = await MegaService.instance.getStorageInfo();
    if (mounted) setState(() => _info = info);
  }

  @override
  Widget build(BuildContext context) {
    if (_info == null) return const SizedBox.shrink();
    final pct = _info!.usedPercent;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD90007).withValues(alpha: 0.2)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 24, height: 24,
            decoration: const BoxDecoration(
                color: Color(0xFFD90007), shape: BoxShape.circle),
            child: const Center(
              child: Text('M',
                  style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      height: 1.0)),
            ),
          ),
          const SizedBox(width: 8),
          Text('MEGA',
              style: GoogleFonts.cairo(
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFD90007))),
          const Spacer(),
          Text(
            '${_info!.usedLabel} / ${_info!.totalLabel}',
            style: GoogleFonts.cairo(fontSize: 11, color: Colors.black45),
          ),
        ]),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: pct / 100,
            backgroundColor: Colors.grey.shade200,
            valueColor: AlwaysStoppedAnimation(
              pct > 85 ? Colors.red : const Color(0xFFD90007),
            ),
            minHeight: 6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${pct.toStringAsFixed(1)}% ${S.isAr ? 'مستخدم' : 'used'}',
          style: GoogleFonts.cairo(fontSize: 11, color: Colors.black45),
        ),
      ]),
    );
  }
}
