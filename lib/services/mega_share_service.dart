import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/strings.dart';

const _kMegaPkg = 'mega.privacy.android.app';
const _channel = MethodChannel('com.example.file_manager_app/storage');

// ─── Mega Share Helper ────────────────────────────────────────────────────────

class MegaShareHelper {
  /// Returns true if MEGA is installed on the device.
  static Future<bool> isInstalled() async {
    try {
      return await _channel.invokeMethod<bool>(
              'isAppInstalled', {'package': _kMegaPkg}) ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// Opens MEGA app or redirects to Play Store if not installed.
  static Future<void> openOrInstall() async {
    try {
      final launched = await _channel.invokeMethod<bool>(
              'launchApp', {'package': _kMegaPkg}) ??
          false;
      if (launched) return;
    } catch (_) {}
    // Not installed → Play Store
    final market = Uri.parse('market://details?id=$_kMegaPkg');
    if (await canLaunchUrl(market)) {
      await launchUrl(market, mode: LaunchMode.externalApplication);
    } else {
      await launchUrl(
        Uri.parse(
            'https://play.google.com/store/apps/details?id=$_kMegaPkg'),
        mode: LaunchMode.externalApplication,
      );
    }
  }

  /// Shows in-app share sheet with MEGA as featured option.
  static Future<void> showShareSheet(
      BuildContext context, List<String> filePaths) async {
    if (filePaths.isEmpty) return;
    final installed = await isInstalled();
    if (!context.mounted) return;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _MegaShareSheet(
          filePaths: filePaths, isMegaInstalled: installed),
    );
  }

  /// Convenience for a single file path.
  static Future<void> shareFile(BuildContext context, String filePath) =>
      showShareSheet(context, [filePath]);
}

// ─── Bottom Sheet Widget ──────────────────────────────────────────────────────

class _MegaShareSheet extends StatelessWidget {
  final List<String> filePaths;
  final bool isMegaInstalled;

  const _MegaShareSheet(
      {required this.filePaths, required this.isMegaInstalled});

  void _systemShare() =>
      Share.shareXFiles(filePaths.map((p) => XFile(p)).toList());

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: S.textDir,
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Handle
            Center(
              child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 14),
            Text(
              S.isAr ? 'مشاركة الملف' : 'Share File',
              style: GoogleFonts.cairo(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.black87),
            ),
            const SizedBox(height: 20),
            Row(children: [
              // ── MEGA tile ────────────────────────────────────────────────
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    if (isMegaInstalled) {
                      // Opens system share where MEGA appears at top
                      _systemShare();
                    } else {
                      MegaShareHelper.openOrInstall();
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD90007).withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                          color: const Color(0xFFD90007)
                              .withValues(alpha: 0.35),
                          width: 1.5),
                    ),
                    child: Column(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                            color: Color(0xFFD90007), shape: BoxShape.circle),
                        child: const Center(
                          child: Text('M',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w900,
                                  height: 1.0)),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        isMegaInstalled
                            ? 'MEGA'
                            : (S.isAr ? 'تثبيت MEGA' : 'Install MEGA'),
                        style: GoogleFonts.cairo(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFD90007)),
                      ),
                      Text(
                        isMegaInstalled
                            ? (S.isAr ? 'رفع مجاني' : 'Free upload')
                            : (S.isAr ? 'مجاناً من المتجر' : 'Free on Store'),
                        style: GoogleFonts.cairo(
                            fontSize: 10, color: Colors.black45),
                      ),
                    ]),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              // ── Normal share tile ────────────────────────────────────────
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    _systemShare();
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                            color: Color(0xFF4A90D9), shape: BoxShape.circle),
                        child: const Icon(Icons.share_rounded,
                            color: Colors.white, size: 24),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        S.isAr ? 'مشاركة' : 'Share',
                        style: GoogleFonts.cairo(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFF4A90D9)),
                      ),
                      Text(
                        S.isAr ? 'تطبيقات أخرى' : 'Other apps',
                        style: GoogleFonts.cairo(
                            fontSize: 10, color: Colors.black45),
                      ),
                    ]),
                  ),
                ),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}
