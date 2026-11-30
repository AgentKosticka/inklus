// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:typed_data';


import 'package:_discoveryapis_commons/_discoveryapis_commons.dart' as commons;
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../l10n/l10n.dart';
import '../models/id.dart';
import '../models/note.dart';
import '../models/notebook.dart';
import 'inklus_format.dart';
import 'backup_crypto.dart';
import 'storage_service.dart';

/// Drive warnings that IU translates and displays.
enum SyncNotice { fileUploaded, noteSynced }

/// States of synchronization of a notebook with Google Drive.
enum SyncStatus {
  /// The local copies are currently with Drive and have been put into a proper sync.
  synced,

  /// Current (up or down) synchronization.
  syncing,

  /// Failed at the last synchronization operation.
  error,

  /// That notebook isn't marked for sync.
  disabled,

  /// No attempt at synchronization has been made.
  pending,
}

/// Review of a note's copy at Drive. Drive keeps earlier versions of each file (about 30 days / 100
/// revisions), so every note's uploading leaves a revamp to be restored.
class DriveRevision {
  final String fileId;
  final String revisionId;
  final DateTime modifiedTime;
  final int sizeBytes;

  const DriveRevision({
    required this.fileId,
    required this.revisionId,
    required this.modifiedTime,
    required this.sizeBytes,
  });
}

/// The copies are encrypted and did not give password (or isn't correct).
class EncryptedBackupException implements Exception {
  const EncryptedBackupException();
  @override
  String toString() => 'EncryptedBackupException';
}

/// To be synonymous with ** Google Drive ** (optional backup).
///
/// Model ** offlines--first **: - All contents (strokes, pages, templates and ** images *) lives
/// in the
///   device and the app works 100% without network and account.
/// - If the user login, each local saved person copies his or her notebook to
///   an "Inklus" folder on your Drive with scope `drive.file` (the app only sees / creates its own
///   files; free 15 GB).
/// - The backup uses its own format ** .inklus ** ([InklusFormat]): a single
///   autocontained file by notebook with document and its embossed images, as do market apps
///   (.Goodnotes / .sdoc).
///
/// The Google session will be restored quietly as you start ([restoreSession]) and access tokens
/// are requested with `authorizationForScopes` (silent) and only consent is activated in explicit
/// actions of the user (button) → "To get up now").
class DriveSyncService extends ChangeNotifier {
  DriveSyncService._();

  /// Unique instance: Session and status of synchronization are shared between library and editor.
  static final DriveSyncService instance = DriveSyncService._();

  static const _driveScope = 'https://www.googleapis.com/auth/drive.file';
  static const _folderName = 'Inklus';
  static const _folderMimeType = 'application/vnd.google-apps.folder';
  static const _inklusMimeType = 'application/x-inklus';

  /// OAuth client ** web ** from Google Cloud project (same as `default_web_client_id` in
  /// `android/app/src/main/res/values/strings.xml`). At Android, Creative Manager requires as
  /// `serverClientId`and an explicit step to avoid dependent on the resort surviving the shrinker.
  static const _serverClientId =
      '895214163532-kbqh115nrc5417lbs3b1sqmsguqqeje4.apps.googleusercontent.com';

  GoogleSignInAccount? _account;
  bool _restoreAttempted = false;

  /// google_sign_in 7 requires `initialize()` ** once ** and wait till I finish before any other
  /// call (otherwise, sign-in misses with "serverClientId have to be provided ").
  Future<void>? _initFuture;
  Future<void> _ensureInitialized() => _initFuture ??= GoogleSignIn.instance
      .initialize(serverClientId: _serverClientId)
      .catchError((Object e) {
        _initFuture = null; // permitir reintentar
        throw e;
      });

  /// Status of document id synchronization.
  final Map<String, SyncStatus> _syncStatus = {};

  /// Reported Callback after a backup / rental (for tema).
  void Function(SyncNotice notice)? onSyncComplete;

  bool get isSignedIn => _account != null;
  String? get email => _account?.email;

  /// Drive integration does not require prior configuration (OAuth customers travel with the ABK).
  /// The property remains to avoid touching the IU.
  bool get isConfigured => true;

  /// Status of synchronization of a notebook.
  SyncStatus statusFor(String documentId) =>
      _syncStatus[documentId] ?? SyncStatus.pending;

  // -------------------------------------------------------------------------------------
  // ---------------------------------------------------------------------------------------------------
  // --- Session

  /// Returns the previous session without interplay (One Tap on Android) or returns null if there's
  /// no session. It's called after starting the app.
  Future<void> restoreSession() async {
    if (_account != null || _restoreAttempted) return;
    _restoreAttempted = true;
    // Google sign-In isn't supported at Linux desktop.
    if (defaultTargetPlatform == TargetPlatform.linux) return;
    try {
      await _ensureInitialized();
      final future = GoogleSignIn.instance.attemptLightweightAuthentication();
      final account = future == null ? null : await future;
      if (account != null) {
        _account = account;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('DriveSyncService.restoreSession: $e');
    }
  }

  /// Technical Detail of the Last login that did not end (code and Google description). Android
  /// reports as "cancelled" both the selector's closure and an poorly registered OAuth client
  /// (SHA-1 from this ABK's signature that isn't at Google Cloud): The IU shows them to distinguish
  /// them.
  String? lastSignInIssue;

  /// Enter interactive login. Fasse back if user cancels.
  Future<bool> signIn() async {
    GoogleSignInAccount account;
    lastSignInIssue = null;
    try {
      await _ensureInitialized();
      account = await GoogleSignIn.instance.authenticate(
        scopeHint: const [_driveScope],
      );
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        lastSignInIssue = '${e.code.name}: ${e.description ?? 'sin descripción'}';
        debugPrint('DriveSyncService.signIn: $lastSignInIssue');
        return false;
      }
      // clientConfigurationError: The OAuth client ID does not match the keystore's SHA-1 or isn't
      // enabled at Google Cloud.
      if (e.code ==
          // ignore: lines_longer_than_80_chars
          GoogleSignInExceptionCode.clientConfigurationError) {
        throw GoogleConfigException(e.description ?? '');
      }
      rethrow;
    }
    _account = account;
    notifyListeners();
    return true;
  }

  /// Just close up and clear up the state.
  Future<void> signOut() async {
    await _ensureInitialized();
    await GoogleSignIn.instance.signOut();
    _account = null;
    _syncStatus.clear();
    notifyListeners();
  }

  /// Switch to another Google account (login and open selector).
  Future<bool> switchAccount() async {
    await signOut();
    return signIn();
  }

  /// Silent Drive Access Token if already authorized and null if consent required.
  Future<String?> _silentToken() async {
    final account = _account;
    if (account == null) return null;
    try {
      final authz = await account.authorizationClient
          .authorizationForScopes(const [_driveScope]);
      return authz?.accessToken;
    } catch (e) {
      debugPrint('DriveSyncService._silentToken: $e');
      return null;
    }
  }

  /// Access Token with permission if necessary. Just call from user interaction (e.g. button).
  Future<String> _interactiveToken() async {
    final account = _account;
    if (account == null) throw const NotSignedInException();
    final authz = await account.authorizationClient
        .authorizeScopes(const [_driveScope]);
    return authz.accessToken;
  }

  /// HTTP client with an access token as an authorisation board.
  http.Client _authClient(String token) => _BearerClient(token);

  // ------------------------------------------------------------------------------------- Backup /
  // restoration (Drive API)
  // -------------------------------------------------------------------------------------------------------------------
  // ---

  /// A .inklus file (exported by the user) to Drive uploaded.
  Future<void> uploadInklusFile(
    Uint8List bytes,
    String fileName, {
    bool promptForConsent = false,
  }) async {
    if (_account == null) throw const NotSignedInException();
    final token = promptForConsent
        ? await _interactiveToken()
        : await _silentToken();      if (token == null) return;

      final client = _authClient(token);
      try {
        final api = drive.DriveApi(client);
        final folderId = await _ensureFolder(api);
        // ignore: unnecessary_lambdas
        final existing = await _findFile(api, folderId, fileName);
      final media = commons.Media(
        Stream<List<int>>.value(bytes),
        bytes.length,
        contentType: _inklusMimeType,
      );
      if (existing == null) {
        await api.files.create(
          drive.File(
            name: fileName,
            mimeType: _inklusMimeType,
            parents: [folderId],
          ),
          uploadMedia: media,
        );
      } else {
        await api.files.update(
          drive.File(name: fileName, mimeType: _inklusMimeType),
          existing.id!,
          uploadMedia: media,
        );
      }
    } finally {
      client.close();
    }
    onSyncComplete?.call(SyncNotice.fileUploaded);
  }

  /// Eliminates a Drive file by fileId.
  Future<void> deleteFile(String fileId) async {
    if (_account == null) throw const NotSignedInException();
    final token = await _interactiveToken();
    final client = _authClient(token);
    try {
      final api = drive.DriveApi(client);
      await api.files.delete(fileId);
    } finally {
      client.close();
    }
  }

  // -------------------------------------------------------------------------
  // Cifrado AES-256-GCM (ver BackupCrypto)
  // -------------------------------------------------------------------------

  Future<Uint8List> _encryptBytes(Uint8List data, String password) =>
      BackupCrypto.encrypt(data, password);

  Future<Uint8List> _decryptBytes(Uint8List data, String password) =>
      BackupCrypto.decrypt(data, password);

  // -------------------------------------------------------------------------
  // Helpers Drive
  // -------------------------------------------------------------------------

  /// Folders have been solved and have been put up with this session (avoid an uploading search).
  final Map<String, String> _folderIds = {};

  /// Search (or create) the root folder "Inklus" and return your id.
  Future<String> _ensureFolder(drive.DriveApi api) async {
    final cached = _folderIds[_folderName];
    if (cached != null) return cached;
    final existing = await api.files.list(
      q: "name = '$_folderName' and "
          "mimeType = '$_folderMimeType' and trashed = false",
      $fields: 'files(id)',
    );
    final files = existing.files ?? [];
    if (files.isNotEmpty && files.first.id != null) {
      return _folderIds[_folderName] = files.first.id!;
    }
    final folder = await api.files.create(
      drive.File(name: _folderName, mimeType: _folderMimeType),
    );
    return _folderIds[_folderName] = folder.id!;
  }

  /// A notebook folder inside "Inklus" (identified by its id, and not by name: rename the notebook
  /// only renombes the folder).
  Future<String> _ensureNotebookFolder(
    drive.DriveApi api,
    String rootId,
    String notebookId,
    String title,
  ) async {
    final name = _cleanName(title, fallback: 'Cuaderno');
    final cached = _folderIds['nb:$notebookId'];
    if (cached != null && _folderTitles['nb:$notebookId'] == name) return cached;
    final found = await api.files.list(
      q: "'$rootId' in parents and mimeType = '$_folderMimeType' and "
          "appProperties has { key='notebookId' and value='$notebookId' } "
          "and trashed = false",
      $fields: 'files(id,name)',
    );
    final hit = (found.files ?? const <drive.File>[]).firstOrNull;
    String id;
    if (hit?.id != null) {
      id = hit!.id!;
      if (hit.name != name) {
        await api.files.update(drive.File(name: name), id);
      }
    } else {
      final created = await api.files.create(drive.File(
        name: name,
        mimeType: _folderMimeType,
        parents: [rootId],
        appProperties: {'notebookId': notebookId},
      ));
      id = created.id!;
    }
    _folderTitles['nb:$notebookId'] = name;
    return _folderIds['nb:$notebookId'] = id;
  }

  final Map<String, String> _folderTitles = {};

  /// Drive-suitable file name / folder (with no separate and no characters that some systems
  /// reject).
  static String _cleanName(String raw, {required String fallback}) {
    final cleaned = raw
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1f]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty) return fallback;
    return cleaned.length > 80 ? cleaned.substring(0, 80).trim() : cleaned;
  }

  /// Find a name file inside the folder.
  Future<drive.File?> _findFile(
    drive.DriveApi api,
    String folderId,
    String name,
  ) async {
    final result = await api.files.list(
      q: "'$folderId' in parents and "
          "name = '$name' and trashed = false",
      $fields: 'files(id,name,parents)',
    );
    final files = result.files ?? [];
    return files.isEmpty ? null : files.first;
  }

  /// Drive note file: for your `appProperties.noteId` (be in the folder that's) and if not by old
  /// name `<id>.inklus` at the root (copies uploaded by earlier versions).
  Future<drive.File?> _findNoteFile(
    drive.DriveApi api,
    String rootId,
    String noteId,
  ) async {
    final result = await api.files.list(
      q: "appProperties has { key='noteId' and value='$noteId' } "
          "and trashed = false",
      $fields: 'files(id,name,parents)',
    );
    final hit = (result.files ?? const <drive.File>[]).firstOrNull;
    if (hit != null) return hit;
    return _findFile(api, rootId, '$noteId.inklus');
  }

  // ------------------------------------------------------------------------------------- Variants
  // for Note (new v2 format)
  // -------------------------------------------------------------------------------------------------------------------
  // ---

  /// Reg an individual Note to Drive as .inklu.file
  ///
  /// Each Note will be independently synchronized to minimize traffic and conflict.
  /// `Inklus/<Cuaderno>/<Nota>.inklus`If you get through [notebookId]The status of that notebook
  /// goes up this way.
  Future<void> backupNote(
    Note note, {
    String? notebookId,
    String? notebookTitle,
    bool promptForConsent = false,
    String? password,
  }) async {
    if (_account == null) throw const NotSignedInException();
    void status(SyncStatus s) {
      _syncStatus[note.id] = s;
      if (notebookId != null) _syncStatus[notebookId] = s;
      notifyListeners();
    }

    status(SyncStatus.syncing);
    final String? token;
    try {
      token = promptForConsent ? await _interactiveToken() : await _silentToken();
    } catch (e) {
      status(SyncStatus.error);
      rethrow;
    }
    if (token == null) {
      status(SyncStatus.pending);
      return;
    }

    try {
      var bytes = await InklusFormat.exportNoteBytes(note);
      if (password != null && password.isNotEmpty) {
        bytes = await _encryptBytes(bytes, password);
      }

      final client = _authClient(token);
      try {
        final api = drive.DriveApi(client);
        final rootId = await _ensureFolder(api);
        final targetId = notebookId == null
            ? rootId
            : await _ensureNotebookFolder(
                api, rootId, notebookId, notebookTitle ?? 'Cuaderno');
        final name = '${_cleanName(note.title, fallback: 'Nota')}.inklus';
        final existing = await _findNoteFile(api, rootId, note.id);
        final media = commons.Media(
          Stream<List<int>>.value(bytes),
          bytes.length,
          contentType: _inklusMimeType,
        );
        final meta = drive.File(
          name: name,
          mimeType: _inklusMimeType,
          appProperties: {'noteId': note.id, 'notebookId': ?notebookId},
        );
        if (existing == null) {
          meta.parents = [targetId];
          await api.files.create(meta, uploadMedia: media);
        } else {
          // If the notebook was renamed / moved or copies are old (root), it's re-posted in its
          // current folder.
          final parents = existing.parents ?? const <String>[];
          final misplaced = !parents.contains(targetId);
          await api.files.update(
            meta,
            existing.id!,
            uploadMedia: media,
            addParents: misplaced ? targetId : null,
            removeParents: misplaced && parents.isNotEmpty ? parents.join(',') : null,
          );
        }
        status(SyncStatus.synced);
        onSyncComplete?.call(SyncNotice.noteSynced);
      } finally {
        client.close();
      }
    } catch (e) {
      status(SyncStatus.error);
      rethrow;
    }
  }

  /// Download a Note from Drive (last-write-wines).
  Future<Note?> restoreNote({
    required String noteId,
    String? password,
  }) async {
    if (_account == null) throw const NotSignedInException();
    final token = await _interactiveToken();
    final client = _authClient(token);
    try {
      final api = drive.DriveApi(client);
      final folderId = await _ensureFolder(api);
      final file = await _findNoteFile(api, folderId, noteId);
      if (file == null) return null;

      final response = await api.files.get(
        file.id!,
        downloadOptions: commons.DownloadOptions.fullMedia,
      );
      if (response is! commons.Media) return null;
      final stream = response.stream;
      final bytesBuilder = BytesBuilder();
      await for (final chunk in stream) {
        bytesBuilder.add(chunk);
      }
      var rawBytes = bytesBuilder.toBytes();
      if (password != null && password.isNotEmpty) {
        rawBytes = await _decryptBytes(rawBytes, password);
      }
      return await InklusFormat.importNoteBytes(rawBytes);
    } finally {
      client.close();
    }
  }

  /// Review of copies of [noteId] at Drive (the most recent first). Unpitted list if note has been
  /// uploaded.
  Future<List<DriveRevision>> listRevisions(String noteId) async {
    if (_account == null) throw const NotSignedInException();
    final client = _authClient(await _interactiveToken());
    try {
      final api = drive.DriveApi(client);
      final folderId = await _ensureFolder(api);
      final file = await _findNoteFile(api, folderId, noteId);
      if (file?.id == null) return const [];
      final list = await api.revisions.list(
        file!.id!,
        $fields: 'revisions(id,modifiedTime,size)',
        pageSize: 200,
      );
      final revisions = [
        for (final r in list.revisions ?? const <drive.Revision>[])
          if (r.id != null)
            DriveRevision(
              fileId: file.id!,
              revisionId: r.id!,
              modifiedTime: r.modifiedTime ?? DateTime.now(),
              sizeBytes: int.tryParse(r.size ?? '') ?? 0,
            ),
      ]..sort((a, b) => b.modifiedTime.compareTo(a.modifiedTime));
      return revisions;
    } finally {
      client.close();
    }
  }

  /// Download a review as [Note] (local images). [EncryptedBackupException] if it's encrypted and
  /// missing the password or isn't correct.
  Future<Note> downloadRevision(DriveRevision revision, {String? password}) async {
    if (_account == null) throw const NotSignedInException();
    final client = _authClient(await _interactiveToken());
    try {
      final resp = await client.get(Uri.parse(
        'https://www.googleapis.com/drive/v3/files/${revision.fileId}'
        '/revisions/${revision.revisionId}?alt=media',
      ));
      if (resp.statusCode != 200) {
        throw http.ClientException('Drive returned ${resp.statusCode}');
      }
      var bytes = resp.bodyBytes;
      if (password != null && password.isNotEmpty) {
        try {
          bytes = await _decryptBytes(bytes, password);
        } catch (_) {
          throw const EncryptedBackupException();
        }
      }
      try {
        return await InklusFormat.importNoteBytes(bytes);
      } on FormatException {
        // A .inklus is an ZIP (ArchiveException That's a FormatException): if it isn't opened, it's
        // encrypted.
        throw const EncryptedBackupException();
      }
    } finally {
      client.close();
    }
  }

  /// Download ** all ** notes `.inklus` That the app has in Drive ("Inklus" folder and its
  /// subfolders by notebook; the embumbed images are extracted to local). Unlegible copies are
  /// omitted.
  Future<List<Note>> downloadAllNotes({String? password}) async =>
      [for (final r in await _downloadAll(password: password)) r.note];

  Future<List<_RemoteNote>> _downloadAll({String? password}) async {
    if (_account == null) throw const NotSignedInException();
    final token = await _interactiveToken();
    final client = _authClient(token);
    try {
      final api = drive.DriveApi(client);
      await _ensureFolder(api);

      // Folder Folder: folder id → (notebook's id, name).
      final folders = <String, (String?, String)>{};
      String? pageToken;
      do {
        final page = await api.files.list(
          q: "mimeType = '$_folderMimeType' and trashed = false",
          $fields: 'nextPageToken,files(id,name,appProperties)',
          pageSize: 200,
          pageToken: pageToken,
        );
        for (final f in page.files ?? const <drive.File>[]) {
          if (f.id != null) {
            folders[f.id!] = (f.appProperties?['notebookId'], f.name ?? '');
          }
        }
        pageToken = page.nextPageToken;
      } while (pageToken != null);

      final out = <_RemoteNote>[];
      pageToken = null;
      do {
        final page = await api.files.list(
          q: "mimeType = '$_inklusMimeType' and trashed = false",
          $fields: 'nextPageToken,files(id,name,parents)',
          pageSize: 100,
          pageToken: pageToken,
        );
        for (final file in page.files ?? const <drive.File>[]) {
          final id = file.id;
          final name = file.name ?? '';
          if (id == null) continue;
          try {
            final resp = await client.get(
              Uri.parse('https://www.googleapis.com/drive/v3/files/$id?alt=media'),
            );
            if (resp.statusCode != 200) continue;
            var bytes = resp.bodyBytes;
            if (password != null && password.isNotEmpty) {
              bytes = await _decryptBytes(bytes, password);
            }
            final folder = [
              for (final p in file.parents ?? const <String>[])
                if (folders[p] != null) folders[p]!,
            ].firstOrNull;
            out.add(_RemoteNote(
              await InklusFormat.importNoteBytes(bytes),
              notebookId: folder?.$1,
              notebookTitle: folder?.$2,
            ));
          } catch (e) {
            debugPrint('DriveSyncService.downloadAllNotes: copia no legible ($name): $e');
          }
        }
        pageToken = page.nextPageToken;
      } while (pageToken != null);
      return out;
    } finally {
      client.close();
    }
  }

  /// Returns the library from Drive (** last-write-wines.**): - if the note exists at local and
  /// Drive's more recent, it's updated
  ///   his notebook,
  /// - if there is no (e.g. a new device), get back to your notebook
  ///   (Drive folder name); if you don't know what it was, you're going to "Drive Recovery."
  Future<LibraryRestoreResult> restoreLibrary(
    StorageService storage, {
    required String fallbackTitle,
  }) async {
    final remote = await _downloadAll();
    // noteId → (cuaderno, nota local)
    final local = <String, (String, Note)>{};
    final localNotebooks = <String>{};
    for (final meta in await storage.loadIndex()) {
      final nb = await storage.loadNotebook(meta.id);
      if (nb == null) continue;
      localNotebooks.add(nb.id);
      for (final n in nb.notes) {
        local[n.id] = (nb.id, n);
      }
    }
    var updated = 0;
    var added = 0;
    // remote notebook → (title, missing notes)
    final missing = <String, (String?, List<Note>)>{};
    for (final r in remote) {
      final note = r.note;
      final hit = local[note.id];
      if (hit == null) {
        final key = r.notebookId ?? '';
        final entry = missing.putIfAbsent(
            key, () => (r.notebookTitle, <Note>[]));
        entry.$2.add(note);
        added++;
      } else if (note.updatedAt.isAfter(hit.$2.updatedAt)) {
        await storage.saveNote(hit.$1, note, touch: false);
        updated++;
      }
    }
    for (final entry in missing.entries) {
      final notes = entry.value.$2
        ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      final nbId = entry.key;
      if (nbId.isNotEmpty && localNotebooks.contains(nbId)) {
        for (final n in notes) {
          await storage.attachNote(nbId, n);
        }
      } else {
        await storage.saveNotebook(Notebook(
          id: nbId.isNotEmpty ? nbId : newId('nb'),
          title: entry.value.$1 ?? fallbackTitle,
          notes: notes,
        ));
      }
    }
    return LibraryRestoreResult(
      found: remote.length,
      updated: updated,
      added: added,
    );
  }
}

/// Loan's loaded with Drive's notebook to his own.
class _RemoteNote {
  const _RemoteNote(this.note, {this.notebookId, this.notebookTitle});
  final Note note;
  final String? notebookId;
  final String? notebookTitle;
}

/// Summary [DriveSyncService.restoreLibrary].
class LibraryRestoreResult {
  const LibraryRestoreResult({
    required this.found,
    required this.updated,
    required this.added,
  });

  /// Notes found at Drive.
  final int found;

  /// Local notes replaced with a more recent version of Drive.
  final int updated;

  /// Notes that did not exist at local level (back to their notebook).
  final int added;

  String message(AppLocalizations l10n) {
    if (found == 0) return l10n.driveRestoreNone;
    if (updated == 0 && added == 0) return l10n.driveRestoreUpToDate;
    return [
      if (updated > 0) l10n.driveRestoreUpdated(updated),
      if (added > 0) l10n.driveRestoreAdded(added),
    ].join(' · ');
  }
}

/// Minimum HTTP client that adds `Authorization: Bearer <token>` at each request (googleapis_auth
/// does not explain his `AuthenticatedClient` as public API, so we use our own backer about
/// `http`).
class _BearerClient extends http.BaseClient {
  _BearerClient(this._token);

  final String _token;
  final http.Client _inner = http.Client();

  /// The maximum time to get an answer (header). Without it, a network that remains hung left the
  /// "synchronization" forever.
  static const _timeout = Duration(seconds: 60);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['Authorization'] = 'Bearer $_token';
    return _inner.send(request).timeout(_timeout);
  }

  @override
  void close() => _inner.close();
}

/// It's necessary to login with Google before uploading / restoring.
class NotSignedInException implements Exception {
  const NotSignedInException();

  @override
  String toString() => 'NotSignedInException';
}

/// Google's OAuth configuration error (unregistered SHA-1, etc).
///
/// [message] That's the original technical detail. The IU shows it into a translated help text
/// (`driveConfigBody`).
class GoogleConfigException implements Exception {
  final String message;
  const GoogleConfigException(this.message);

  @override
  String toString() => message;
}
