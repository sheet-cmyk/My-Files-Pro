import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CloudService {
  static final _auth = FirebaseAuth.instance;
  static final _storage = FirebaseStorage.instance;
  static final _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveMetadataReadonlyScope],
  );

  static const _keyUsed  = 'cloud_used_bytes';
  static const _keyTotal = 'cloud_total_bytes';

  static User? get currentUser => _auth.currentUser;
  static bool get isSignedIn => _auth.currentUser != null;
  static Stream<User?> get authStream => _auth.authStateChanges();

  // ── Auth ────────────────────────────────────────────────────────────────────

  static Future<User?> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;
      final auth = await googleUser.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken: auth.idToken,
      );
      return (await _auth.signInWithCredential(cred)).user;
    } catch (_) {
      return null;
    }
  }

  static Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth.signOut();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_keyUsed);
    await prefs.remove(_keyTotal);
  }

  // ── Google Drive quota ───────────────────────────────────────────────────────

  /// Returns cached quota instantly (null if never fetched before).
  static Future<({double usedBytes, double totalBytes})?> getCachedQuota() async {
    final prefs = await SharedPreferences.getInstance();
    final used  = prefs.getDouble(_keyUsed);
    final total = prefs.getDouble(_keyTotal);
    if (used == null || total == null || total == 0) return null;
    return (usedBytes: used, totalBytes: total);
  }

  /// Fetches live quota from Google Drive API and caches the result.
  static Future<({double usedBytes, double totalBytes})?> getDriveQuota() async {
    if (!isSignedIn) return null;
    try {
      // prefer already-signed-in account to avoid an extra round-trip
      final account = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
      if (account == null) return null;
      final headers  = await account.authHeaders;
      final client   = _AuthClient(headers);
      final driveApi = drive.DriveApi(client);
      final about    = await driveApi.about.get($fields: 'storageQuota');
      client.close();
      final q = about.storageQuota;
      if (q == null) return null;

      final result = (
        usedBytes:  double.tryParse(q.usage ?? '0') ?? 0,
        totalBytes: double.tryParse(q.limit ?? '0') ?? 0,
      );

      // persist so next launch shows data instantly
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_keyUsed,  result.usedBytes);
      await prefs.setDouble(_keyTotal, result.totalBytes);

      return result;
    } catch (_) {
      return null;
    }
  }

  // ── Firebase Storage ─────────────────────────────────────────────────────────

  static String get _uid => currentUser!.uid;

  static Future<List<Reference>> listFiles() async {
    if (!isSignedIn) return [];
    try {
      return (await _storage.ref('users/$_uid').listAll()).items;
    } catch (_) {
      return [];
    }
  }

  static Future<String?> uploadFile(
    File file,
    String remoteName, {
    void Function(double)? onProgress,
  }) async {
    if (!isSignedIn) return null;
    try {
      final ref  = _storage.ref('users/$_uid/$remoteName');
      final task = ref.putFile(file);
      if (onProgress != null) {
        task.snapshotEvents.listen((snap) {
          if (snap.totalBytes > 0) {
            onProgress(snap.bytesTransferred / snap.totalBytes);
          }
        });
      }
      await task;
      return await ref.getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteFile(String remoteName) async {
    if (!isSignedIn) return false;
    try {
      await _storage.ref('users/$_uid/$remoteName').delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<File?> downloadFile(Reference ref, String localPath) async {
    try {
      final file = File(localPath);
      await ref.writeToFile(file);
      return file;
    } catch (_) {
      return null;
    }
  }
}

// ── Authenticated HTTP client for googleapis ─────────────────────────────────

class _AuthClient extends http.BaseClient {
  final Map<String, String> _headers;
  final http.Client _inner = http.Client();

  _AuthClient(this._headers);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(_headers);
    return _inner.send(request);
  }

  @override
  void close() {
    _inner.close();
    super.close();
  }
}
