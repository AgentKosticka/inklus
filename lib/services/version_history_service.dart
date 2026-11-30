// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../models/note.dart';
import 'file_utils.dart';
import 'storage_service.dart';

/// A saved version of a note.
class NoteVersion {
  final String noteId;
  final DateTime savedAt;
  final int sizeBytes;
  final String path;

  const NoteVersion({
    required this.noteId,
    required this.savedAt,
    required this.sizeBytes,
    required this.path,
  });
}

/// History of ** local ** versions (offline, without account).
///
/// Stretch compressed snapshots from each note at
/// `<appSupport>/inklus/versions/<noteId>/<millis>.json.gz` and keeps [maxVersions] more recent. To
/// complete (does not replace) revisions to Google Drive.
class VersionHistoryService {
  VersionHistoryService({
    StorageService? storage,
    this.maxVersions = 20,
    this.minInterval = const Duration(minutes: 10),
  }) : _storage = storage ?? StorageService.instance;

  final StorageService _storage;

  /// Maximum number of versions per note (older ones are deleted).
  final int maxVersions;

  /// Minimum separation between automatic snapshots.
  final Duration minInterval;

  Future<Directory> _dirFor(String noteId) async {
    final base = await _storage.baseDirectory();
    // The id comes from our own models but it's also healed.
    final safe = noteId.replaceAll(RegExp(r'[^A-Za-z0-9_\-]'), '_');
    return Directory('${base.path}/versions/$safe');
  }

  /// List the versions of a note, from the most recent to the oldest.
  Future<List<NoteVersion>> list(String noteId) async {
    final dir = await _dirFor(noteId);
    if (!await dir.exists()) return [];
    final versions = <NoteVersion>[];
    await for (final entity in dir.list()) {
      if (entity is! File || !entity.path.endsWith('.json.gz')) continue;
      final name = entity.uri.pathSegments.last;
      final millis = int.tryParse(name.split('.').first);
      if (millis == null) continue;
      versions.add(NoteVersion(
        noteId: noteId,
        savedAt: DateTime.fromMillisecondsSinceEpoch(millis),
        sizeBytes: await entity.length(),
        path: entity.path,
      ));
    }
    versions.sort((a, b) => b.savedAt.compareTo(a.savedAt));
    return versions;
  }

  /// Save a snapshot of [note].
  ///
  /// Yes [force] Fasse, omits if the latest version is more recent than [minInterval]. Reacts true
  /// if a new version was written.
  Future<bool> snapshot(Note note, {bool force = false}) async {
    try {
      final existing = await list(note.id);
      if (!force &&
          existing.isNotEmpty &&
          DateTime.now().difference(existing.first.savedAt) < minInterval) {
        return false;
      }
      final json = jsonEncode(note.toJson());
      final bytes = gzip.encode(utf8.encode(json));
      final dir = await _dirFor(note.id);
      var millis = DateTime.now().millisecondsSinceEpoch;
      // Avoid collisions if you save two versions of them at the same more.
      if (existing.isNotEmpty &&
          existing.first.savedAt.millisecondsSinceEpoch >= millis) {
        millis = existing.first.savedAt.millisecondsSinceEpoch + 1;
      }
      await writeAtomic(File('${dir.path}/$millis.json.gz'), bytes);
      await _prune(note.id);
      return true;
    } catch (e) {
      debugPrint('VersionHistoryService.snapshot: $e');
      return false;
    }
  }

  /// Loads the contents of a version.
  Future<Note> load(NoteVersion version) async {
    final raw = utf8.decode(gzip.decode(await File(version.path).readAsBytes()));
    return Note.fromJson(await decodeJsonAsync(raw) as Map<String, dynamic>);
  }

  /// Expand versions that exceed [maxVersions].
  Future<void> _prune(String noteId) async {
    final versions = await list(noteId);
    for (final v in versions.skip(maxVersions)) {
      try {
        await File(v.path).delete();
      } catch (e) {
        debugPrint('VersionHistoryService._prune: $e');
      }
    }
  }
}
