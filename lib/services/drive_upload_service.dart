import 'dart:io';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class DriveUploadService {
  static const _appFolderName = 'حافظة ذكية';
  static const _folderIdKey   = 'drive_upload_folder_id';
  static const _scope = 'https://www.googleapis.com/auth/drive.file';

  static final _googleSignIn = GoogleSignIn(scopes: [_scope]);

  // ── Auth ──────────────────────────────────────────────────────────────────

  static Future<bool> isSignedIn() => _googleSignIn.isSignedIn();

  static Future<bool> signIn() async {
    try {
      final account = await _googleSignIn.signIn();
      return account != null;
    } catch (_) {
      return false;
    }
  }

  static Future<void> signOut() => _googleSignIn.signOut();

  // ── Upload ────────────────────────────────────────────────────────────────

  /// Uploads [file] to the "حافظة ذكية" folder in Google Drive.
  /// Returns true on success.
  static Future<bool> uploadFile(File file) async {
    try {
      var account = _googleSignIn.currentUser;
      account ??= await _googleSignIn.signInSilently();
      if (account == null) return false;

      final headers  = await account.authHeaders;
      final client   = _AuthClient(headers);
      final api      = drive.DriveApi(client);

      final folderId = await _getOrCreateFolder(api);
      if (folderId == null) { client.close(); return false; }

      final name     = p.basename(file.path);
      final length   = await file.length();
      final driveFile = drive.File()
        ..name    = name
        ..parents = [folderId];

      await api.files.create(
        driveFile,
        uploadMedia: drive.Media(file.openRead(), length),
      );
      client.close();
      return true;
    } catch (_) {
      return false;
    }
  }

  // ── Private helpers ───────────────────────────────────────────────────────

  static Future<String?> _getOrCreateFolder(drive.DriveApi api) async {
    final prefs    = await SharedPreferences.getInstance();
    final cachedId = prefs.getString(_folderIdKey);

    if (cachedId != null) {
      try {
        await api.files.get(cachedId, $fields: 'id');
        return cachedId;
      } catch (_) {
        await prefs.remove(_folderIdKey);
      }
    }

    // Search for existing folder
    try {
      final q = "name='$_appFolderName'"
          " and mimeType='application/vnd.google-apps.folder'"
          " and trashed=false";
      final list = await api.files.list(q: q, $fields: 'files(id)');
      if (list.files != null && list.files!.isNotEmpty) {
        final id = list.files!.first.id!;
        await prefs.setString(_folderIdKey, id);
        return id;
      }
    } catch (_) {}

    // Create folder
    try {
      final folder = drive.File()
        ..name     = _appFolderName
        ..mimeType = 'application/vnd.google-apps.folder';
      final created = await api.files.create(folder, $fields: 'id');
      if (created.id != null) {
        await prefs.setString(_folderIdKey, created.id!);
        return created.id;
      }
    } catch (_) {}

    return null;
  }
}

// ── Auth HTTP client ─────────────────────────────────────────────────────────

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
  void close() { _inner.close(); super.close(); }
}
