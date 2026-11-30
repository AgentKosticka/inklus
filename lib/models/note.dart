// SPDX-License-Identifier: GPL-3.0-or-later
import 'flashcard.dart';
import 'page.dart';
import 'id.dart';

/// Audio recording of a note. [path] That's absolute, how `ImageItem.localPath` (complete backup
/// re-mapia) and new recordings will be `AppPaths.audio(noteId)`.
class AudioRecording {
  final String id;
  final String path;
  final int startedAt; // ms desde epoch (casa con `Stroke.ts`)
  final int durationMs;

  const AudioRecording({
    required this.id,
    required this.path,
    required this.startedAt,
    required this.durationMs,
  });

  factory AudioRecording.fromJson(Map<String, dynamic> j) => AudioRecording(
        id: j['id'] as String,
        path: j['path'] as String,
        startedAt: (j['startedAt'] as num).toInt(),
        durationMs: (j['durationMs'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'path': path, 'startedAt': startedAt, 'durationMs': durationMs};

  AudioRecording withPath(String p) =>
      AudioRecording(id: id, path: p, startedAt: startedAt, durationMs: durationMs);
}

/// A note inside a notebook.
///
/// That's equal to model. `Document` It contains pages, metadata and editing status. It serializes
/// as individual JSON at `<appSupport>/inklus/notes/<id>.json`.
class Note {
  /// Version of the note's disc scheme. To put it up with an incompatible JSON and migrate to
  /// [Note.fromJson] as `schemaVersion`.
  static const currentSchema = 1;

  final String id;
  String title;
  DateTime createdAt;
  DateTime updatedAt;
  final List<Page> pages;

  /// Audio recordings synchronized with writing.
  final List<AudioRecording> recordings;

  /// Study cards made with areas of their pages.
  final List<Flashcard> flashcards;

  Note({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.pages,
    List<AudioRecording>? recordings,
    List<Flashcard>? flashcards,
  })  : recordings = recordings ?? [],
        flashcards = flashcards ?? [];

  factory Note.newBlank({String? id, String? title}) => Note(
        id: id ?? newId('note'),
        title: title ?? 'Sin título',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        pages: [Page.blank()],
      );

  /// Create a Note from a JSON (individual file format).
  factory Note.fromJson(Map<String, dynamic> json) => Note(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Sin título',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.now(),
        updatedAt:
            DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
                DateTime.now(),
        pages: (json['pages'] as List? ?? [])
            .map((p) => Page.fromJson(p as Map<String, dynamic>))
            .toList(),
        recordings: [
          for (final r in json['recordings'] as List? ?? const [])
            if (r is Map<String, dynamic>) AudioRecording.fromJson(r),
        ],
        flashcards: [
          for (final c in json['flashcards'] as List? ?? const [])
            if (c is Map<String, dynamic>) Flashcard.fromJson(c),
        ],
      );

  /// It creates a Note from an old document legacy.
  ///
  /// It's used during A3 migration: it takes the intact contents of the Loan Document and turns it
  /// into a Note.
  factory Note.fromLegacyDocument(Map<String, dynamic> docJson) =>
      Note.fromJson(docJson);

  Map<String, dynamic> toJson() => {
        'schemaVersion': currentSchema,
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pages': pages.map((p) => p.toJson()).toList(),
        if (recordings.isNotEmpty) 'recordings': [for (final r in recordings) r.toJson()],
        if (flashcards.isNotEmpty) 'flashcards': [for (final c in flashcards) c.toJson()],
      };

  /// Fold the updatedAt as currently.
  void touch() => updatedAt = DateTime.now();
}
