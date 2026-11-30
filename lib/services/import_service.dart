// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';
import 'dart:isolate';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';

import '../models/document.dart';
import '../models/id.dart';
import '../models/note.dart';
import '../models/notebook.dart';
import 'inklus_format.dart';
import 'storage_service.dart';
import 'app_errors.dart';
import '../l10n/l10n.dart';

/// What contains a file that the user wants to import.
enum ImportKind {
  /// `.inklus` v2: a complete notebook (format.json + notebook.json).
  notebook,

  /// `.inklus` v1 (document.json): becomes a notebook with a note.
  legacyDocument,

  /// Full library backup (backup.json / index.json).
  fullBackup,
}

/// The result of an importation, ready to be shown to the user.
class ImportResult {
  const ImportResult(this.kind, {this.title = '', this.count = 0, this.notebookId});

  final ImportKind kind;

  /// Tittle of imported notebook and its number of notes (or notebooks in complete backup): with
  /// them the IU arms the translated message.
  final String title;
  final int count;

  String message(AppLocalizations l10n) => switch (kind) {
        ImportKind.fullBackup => l10n.importBackupRestored(count),
        ImportKind.notebook => l10n.importNotebookDone(title, count),
        ImportKind.legacyDocument => l10n.importNotebookSimple(title),
      };

  /// A notebook (null in a complete backup).
  final String? notebookId;
}

/// Unique point of importation: ** detects the type by the content **, and not by extension.
/// That's how they are accepted `.inklus`, backups `.zip` and `.inklus` that Android / Drive
/// renamed `.zip` or `.inklus.zip` (The container is an ZIP and some managers add the extension).
abstract final class ImportService {
  /// Open file selector. Android /iOS does not leg by extension: `.inklus` have no MIME type
  /// registered and the filter would hide the files (or just let them see `.zip`).
  static Future<Uint8List?> pickFile() async =>
      (await pickPlatformFile())?.xFile.readAsBytes();

  /// How [pickFile]but keeps the name of the chosen file.
  static Future<PlatformFile?> pickPlatformFile() async {
    final mobile = defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS;
    final files = mobile
        ? await FilePicker.pickFiles(type: FileType.any)
        : await FilePicker.pickFiles(
            type: FileType.custom,
            allowedExtensions: const ['inklus', 'zip'],
          );
    return files.isEmpty ? null : files.first;
  }

  /// Detects file type. [FormatException] If it's not Inklus's.
  static Future<ImportKind> detect(Uint8List bytes) async {
    final names = await Isolate.run(() {
      try {
        return ZipDecoder().decodeBytes(bytes).files.map((f) => f.name).toSet();
      } catch (_) {
        return <String>{};
      }
    });
    return kindFor(names);
  }

  /// Regulation of detection from name of ZIP entries.
  @visibleForTesting
  static ImportKind kindFor(Set<String> names) {
    if (names.contains('backup.json') || names.contains('index.json')) {
      return ImportKind.fullBackup;
    }
    // A loose note (Drive copies, ".inklus copies") is v1 even if with format.json: commands the
    // content entry.
    if (names.contains('notebook.json')) return ImportKind.notebook;
    if (names.contains('document.json')) return ImportKind.legacyDocument;
    throw const AppError(AppErrorCode.notInklus);
  }

  /// It matters [bytes] at the library and describes what was done.
  static Future<ImportResult> importBytes(
    Uint8List bytes, {
    StorageService? storage,
    @visibleForTesting Directory? extractTo,
  }) async {
    final s = storage ?? StorageService.instance;
    final kind = await detect(bytes);
    switch (kind) {
      case ImportKind.fullBackup:
        final count = await s.importFullBackup(bytes);
        return ImportResult(kind, count: count);
      case ImportKind.notebook:
      case ImportKind.legacyDocument:
        final Object result;
        try {
          result = await InklusFormat.importAuto(bytes, extractTo: extractTo);
        } on Error {
          // JSON with unexpected types / structure (TypeError, RangeError): The file is damaged or
          // isn't our own; legible error, but not raw text.
          throw const AppError(AppErrorCode.notInklus);
        }
        if (result is Notebook) {
          await s.saveNotebook(result);
          return ImportResult(
            kind,
            title: result.title,
            count: result.notes.length,
            notebookId: result.id,
          );
        }
        final doc = result as Document;
        // New Id: The original note can be followed at the library and two notebooks should not
        // share `notes/<id>.json`.
        final note = Note(
          id: newId('note'),
          title: doc.title,
          createdAt: doc.createdAt,
          updatedAt: doc.updatedAt,
          pages: doc.pages,
          recordings: doc.recordings,
          flashcards: doc.flashcards,
        );
        final nb = Notebook(id: newId('nb'), title: doc.title, notes: [note]);
        await s.saveNotebook(nb);
        return ImportResult(kind, title: doc.title, notebookId: nb.id);
    }
  }
}
