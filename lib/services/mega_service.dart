import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart'
    as fss;
import 'package:path/path.dart' as p;

// ── Result types ──────────────────────────────────────────────────────────────

class MegaStorageInfo {
  final int bytesUsed;
  final int bytesTotal;

  const MegaStorageInfo({required this.bytesUsed, required this.bytesTotal});

  double get usedPercent =>
      bytesTotal > 0 ? (bytesUsed / bytesTotal * 100).clamp(0, 100) : 0;

  String get usedLabel  => _fmt(bytesUsed);
  String get totalLabel => _fmt(bytesTotal);

  static String _fmt(int bytes) {
    if (bytes <= 0)         return '0 B';
    if (bytes < 1024)       return '$bytes B';
    if (bytes < 1048576)    return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1073741824) return '${(bytes / 1048576).toStringAsFixed(1)} MB';
    return '${(bytes / 1073741824).toStringAsFixed(2)} GB';
  }
}

// ── MegaService ───────────────────────────────────────────────────────────────

class MegaService {
  MegaService._();
  static final MegaService instance = MegaService._();

  static const _emailKey    = 'mega_email_v1';
  static const _passwordKey = 'mega_password_v1';
  static final  _storage    = fss.FlutterSecureStorage(
    aOptions: fss.AndroidOptions(encryptedSharedPreferences: true),
  );

  HeadlessInAppWebView? _headless;
  InAppWebViewController? _ctrl;
  bool _bridgeReady = false;
  int  _nextId      = 0;

  final Map<int, Completer<Map<String, dynamic>>> _pending = {};

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  Future<void> _ensureReady() async {
    if (_bridgeReady) return;
    if (_headless != null) {
      // Already initialising — wait
      await Future.doWhile(() async {
        await Future.delayed(const Duration(milliseconds: 80));
        return !_bridgeReady;
      }).timeout(const Duration(seconds: 15));
      return;
    }

    final completer = Completer<void>();

    _headless = HeadlessInAppWebView(
      initialFile: 'assets/mega_bridge/index.html',
      onWebViewCreated: (ctrl) {
        _ctrl = ctrl;
        ctrl.addJavaScriptHandler(
          handlerName: 'onMegaResult',
          callback: _handleResult,
        );
      },
      onLoadStop: (ctrl, _) async {
        // Poll until megaBridgeReady is true (JS sets it after loading)
        for (int i = 0; i < 50; i++) {
          await Future.delayed(const Duration(milliseconds: 100));
          final ready = await ctrl.evaluateJavascript(
              source: 'window.megaBridgeReady === true');
          if (ready == true) break;
        }
        _bridgeReady = true;
        if (!completer.isCompleted) completer.complete();
      },
      onReceivedError: (ctrl, req, err) {
        debugPrint('[MegaService] WebView error: ${err.description}');
        if (!completer.isCompleted) {
          completer.completeError(err.description);
        }
      },
    );

    await _headless!.run();
    await completer.future.timeout(const Duration(seconds: 15));
  }

  void _handleResult(List<dynamic> args) {
    final raw  = jsonDecode(args[0] as String) as Map<String, dynamic>;
    final id   = raw['id'] as int;
    final comp = _pending.remove(id);
    if (comp == null) return;

    if (raw['error'] != null) {
      comp.completeError(raw['error'].toString());
    } else {
      comp.complete((raw['result'] as Map?)?.cast<String, dynamic>() ?? {});
    }
  }

  // ── JS call helper ─────────────────────────────────────────────────────────

  Future<Map<String, dynamic>> _js(String fn, List<dynamic> args,
      {Duration? timeout}) async {
    await _ensureReady();
    final id   = ++_nextId;
    final comp = Completer<Map<String, dynamic>>();
    _pending[id] = comp;

    // Build: fn(id, arg1, arg2, ...)
    final argsPart = args.map(jsonEncode).join(', ');
    await _ctrl!.evaluateJavascript(source: '$fn($id, $argsPart);');

    return comp.future.timeout(timeout ?? const Duration(seconds: 60));
  }

  // ── Public API ─────────────────────────────────────────────────────────────

  /// Login with email + password. Saves credentials for auto-restore.
  Future<({bool success, String? error, MegaStorageInfo? info})> login(
      String email, String password) async {
    try {
      final result = await _js('megaLogin', [email, password]);
      if (result['success'] == true) {
        await _storage.write(key: _emailKey,    value: email);
        await _storage.write(key: _passwordKey, value: password);
        final info = _parseInfo(result);
        return (success: true, error: null, info: info);
      }
      return (success: false, error: 'Login failed', info: null);
    } catch (e) {
      return (success: false, error: e.toString(), info: null);
    }
  }

  /// Try to restore a previous session. Returns false if no saved credentials.
  Future<bool> restoreSession() async {
    final email    = await _storage.read(key: _emailKey);
    final password = await _storage.read(key: _passwordKey);
    if (email == null || password == null) return false;
    final r = await login(email, password);
    return r.success;
  }

  /// Returns true if credentials are stored (user logged in before).
  Future<bool> isLoggedIn() async =>
      (await _storage.read(key: _emailKey)) != null;

  /// Upload a local file to the Meka folder in the user's MEGA account.
  Future<bool> uploadFile(File file) async {
    try {
      final bytes  = await file.readAsBytes();
      final base64 = base64Encode(bytes);
      final name   = p.basename(file.path);
      final result = await _js('megaUpload', [name, base64]);
      return result['success'] == true;
    } catch (e) {
      debugPrint('[MegaService] upload error: $e');
      return false;
    }
  }

  /// Get current storage usage from the user's MEGA account.
  Future<MegaStorageInfo> getStorageInfo() async {
    try {
      final result = await _js('megaStorageInfo', []);
      return _parseInfo(result)!;
    } catch (_) {
      return const MegaStorageInfo(bytesUsed: 0, bytesTotal: 0);
    }
  }

  /// Ensure the Meka folder exists (idempotent).
  Future<void> ensureFolder() async {
    await _js('megaEnsureFolder', []);
  }

  /// List all files currently in the Meka folder on MEGA.
  Future<List<({String nodeId, String name, int size})>> listMekaFiles() async {
    try {
      final result = await _js('megaListFiles', []);
      final raw = (result['files'] as List? ?? []);
      return raw.map((f) {
        final m = f as Map<String, dynamic>;
        return (
          nodeId: m['nodeId'] as String,
          name:   m['name']   as String,
          size:   (m['size']  as num).toInt(),
        );
      }).toList();
    } catch (_) {
      return [];
    }
  }

  /// Download one file from MEGA and return its raw bytes.
  Future<Uint8List?> downloadFile(String nodeId) async {
    try {
      final result = await _js(
        'megaDownloadFile', [nodeId],
        timeout: const Duration(minutes: 5),
      );
      return base64Decode(result['base64'] as String);
    } catch (e) {
      debugPrint('[MegaService] download error: $e');
      return null;
    }
  }

  /// Download every file in Meka that does not already exist in [localDir].
  /// Calls [onProgress] with (filesRestored, totalToRestore) after each file.
  /// Returns the number of files actually restored.
  Future<int> syncToDirectory(
    Directory localDir, {
    void Function(int done, int total)? onProgress,
  }) async {
    if (!localDir.existsSync()) await localDir.create(recursive: true);

    final remote = await listMekaFiles();
    if (remote.isEmpty) return 0;

    final localNames = localDir
        .listSync()
        .whereType<File>()
        .map((f) => p.basename(f.path))
        .toSet();

    final missing = remote.where((f) => !localNames.contains(f.name)).toList();
    int done = 0;

    for (final f in missing) {
      final bytes = await downloadFile(f.nodeId);
      if (bytes != null) {
        await File('${localDir.path}/${f.name}').writeAsBytes(bytes);
        done++;
      }
      onProgress?.call(done, missing.length);
    }
    return done;
  }

  /// Delete a file from MEGA by its nodeId.
  Future<bool> deleteFile(String nodeId) async {
    try {
      final result = await _js('megaDeleteFile', [nodeId]);
      return result['success'] == true;
    } catch (e) {
      debugPrint('[MegaService] delete error: $e');
      return false;
    }
  }

  /// Delete a file from the Meka folder by its local filename.
  Future<bool> deleteFileByName(String name) async {
    try {
      // Ensure bridge is ready and session is active
      await _ensureReady();
      final files = await listMekaFiles();
      final match = files.where((f) => f.name == name).firstOrNull;
      if (match == null) return true; // not on cloud, nothing to do
      return await deleteFile(match.nodeId);
    } catch (e) {
      debugPrint('[MegaService] deleteFileByName error: $e');
      return false;
    }
  }

  /// Logout and clear saved credentials.
  Future<void> logout() async {
    try { await _js('megaLogout', []); } catch (_) {}
    await _storage.delete(key: _emailKey);
    await _storage.delete(key: _passwordKey);
  }

  void dispose() {
    _headless?.dispose();
    _headless    = null;
    _bridgeReady = false;
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  MegaStorageInfo? _parseInfo(Map<String, dynamic> r) {
    final used  = (r['bytesUsed']  as num?)?.toInt();
    final total = (r['bytesTotal'] as num?)?.toInt();
    if (used == null || total == null) return null;
    return MegaStorageInfo(bytesUsed: used, bytesTotal: total);
  }
}
