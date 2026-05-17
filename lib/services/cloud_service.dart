import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CloudService {
  static final _auth        = FirebaseAuth.instance;
  static final _storage     = FirebaseStorage.instance;
  static final _googleSignIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveMetadataReadonlyScope],
  );

  static const _keyUsed  = 'cloud_used_bytes';
  static const _keyTotal = 'cloud_total_bytes';
  static const _keep     = '.keep';

  static User? get currentUser => _auth.currentUser;
  static bool  get isSignedIn  => _auth.currentUser != null;
  static Stream<User?> get authStream => _auth.authStateChanges();

  // ── Auth ────────────────────────────────────────────────────────────────────

  static Future<User?> signInWithGoogle() async {
    try {
      final googleUser = await _googleSignIn.signIn();
      if (googleUser == null) return null;
      final auth = await googleUser.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: auth.accessToken,
        idToken:     auth.idToken,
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

  static Future<({double usedBytes, double totalBytes})?> getCachedQuota() async {
    final prefs = await SharedPreferences.getInstance();
    final used  = prefs.getDouble(_keyUsed);
    final total = prefs.getDouble(_keyTotal);
    if (used == null || total == null || total == 0) return null;
    return (usedBytes: used, totalBytes: total);
  }

  static Future<({double usedBytes, double totalBytes})?> getDriveQuota() async {
    if (!isSignedIn) return null;
    try {
      final account  = _googleSignIn.currentUser ?? await _googleSignIn.signInSilently();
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
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble(_keyUsed,  result.usedBytes);
      await prefs.setDouble(_keyTotal, result.totalBytes);
      return result;
    } catch (_) {
      return null;
    }
  }

  // ── Firebase Storage — paths ─────────────────────────────────────────────────

  static String get _root => 'users/${currentUser!.uid}';

  // ── Listing ──────────────────────────────────────────────────────────────────

  /// Lists folders (prefixes) and root-level files.
  static Future<({List<Reference> folders, List<Reference> files})> listRoot() async {
    if (!isSignedIn) return (folders: <Reference>[], files: <Reference>[]);
    try {
      final result = await _storage.ref(_root).listAll();
      return (
        folders: result.prefixes,
        files:   result.items.where((r) => r.name != _keep).toList(),
      );
    } catch (_) {
      return (folders: <Reference>[], files: <Reference>[]);
    }
  }

  /// Lists files inside a folder reference, hiding the .keep placeholder.
  static Future<List<Reference>> listFilesInFolder(Reference folder) async {
    if (!isSignedIn) return [];
    try {
      final result = await folder.listAll();
      return result.items.where((r) => r.name != _keep).toList();
    } catch (_) {
      return [];
    }
  }

  // ── Folders ──────────────────────────────────────────────────────────────────

  /// Creates a folder by uploading a tiny placeholder.
  /// Returns null on success, or an error string on failure.
  static Future<String?> createFolder(String name) async {
    if (!isSignedIn) return 'not_signed_in';
    try {
      await _storage.ref('$_root/$name/$_keep').putString('_');
      return null;
    } catch (e) {
      return e.toString();
    }
  }

  /// Deletes all files in a folder (including .keep placeholder).
  static Future<bool> deleteFolderWithContents(Reference folder) async {
    if (!isSignedIn) return false;
    try {
      final result = await folder.listAll();
      for (final item in result.items) {
        await item.delete();
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Moves all files from [folder] to [destFolderPath] (download + re-upload).
  static Future<bool> renameFolder(Reference folder, String newName) async {
    if (!isSignedIn) return false;
    try {
      final files = await folder.listAll();
      final dir   = await _tempDir();
      for (final item in files.items) {
        if (item.name == _keep) continue;
        final local = File('${dir.path}/${item.name}');
        await item.writeToFile(local);
        await _storage.ref('$_root/$newName/${item.name}').putFile(local);
        await item.delete();
        await local.delete();
      }
      // remove old .keep
      try { await _storage.ref('${folder.fullPath}/$_keep').delete(); } catch (_) {}
      // create new .keep
      await _storage.ref('$_root/$newName/$_keep').putString('');
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── Local display-name overrides (SharedPreferences) ─────────────────────────

  static Future<String> getFolderDisplayName(Reference folder) async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('folder_${folder.fullPath}') ?? folder.name;
  }

  static Future<void> setFolderDisplayName(Reference folder, String name) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('folder_${folder.fullPath}', name);
  }

  // ── Files ────────────────────────────────────────────────────────────────────

  /// Uploads [file] to an arbitrary [storagePath].
  static Future<bool> uploadFileToPath(
    File file,
    String storagePath, {
    void Function(double)? onProgress,
  }) async {
    if (!isSignedIn) return false;
    try {
      final ref  = _storage.ref(storagePath);
      final task = ref.putFile(file);
      if (onProgress != null) {
        task.snapshotEvents.listen((snap) {
          if (snap.totalBytes > 0) {
            onProgress(snap.bytesTransferred / snap.totalBytes);
          }
        });
      }
      await task;
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Moves a file to a different folder.
  static Future<bool> moveFile(Reference ref, String destFolderPath) async {
    if (!isSignedIn) return false;
    try {
      final dir   = await _tempDir();
      final local = File('${dir.path}/${ref.name}');
      await ref.writeToFile(local);
      await _storage.ref('$destFolderPath/${ref.name}').putFile(local);
      await ref.delete();
      await local.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Returns the public download URL for sharing.
  static Future<String?> getDownloadUrl(Reference ref) async {
    try {
      return await ref.getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  /// Downloads a file to [localPath] and returns the [File].
  static Future<File?> downloadFile(Reference ref, String localPath) async {
    try {
      final file = File(localPath);
      await ref.writeToFile(file);
      return file;
    } catch (_) {
      return null;
    }
  }

  /// Deletes any storage reference.
  static Future<bool> deleteRef(Reference ref) async {
    try {
      await ref.delete();
      return true;
    } catch (_) {
      return false;
    }
  }

  // kept for backward compatibility with home_screen upload
  static Future<String?> uploadFile(
    File file,
    String remoteName, {
    void Function(double)? onProgress,
  }) async {
    final ok = await uploadFileToPath(file, '$_root/$remoteName', onProgress: onProgress);
    if (!ok) return null;
    try {
      return await _storage.ref('$_root/$remoteName').getDownloadURL();
    } catch (_) {
      return null;
    }
  }

  static Future<bool> deleteFile(String remoteName) async =>
      deleteRef(_storage.ref('$_root/$remoteName'));

  // ── Helpers ──────────────────────────────────────────────────────────────────

  static Future<Directory> _tempDir() async {
    // path_provider not imported here — use dart:io Directory.systemTemp
    return Directory.systemTemp;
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
