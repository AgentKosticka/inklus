// SPDX-License-Identifier: GPL-3.0-or-later
import 'note.dart';
import 'id.dart';

/// A notebook containing one or more notes.
///
/// That's the top level of the data hierarchy: `Notebook` → `Note` → `Page` →
/// `Stroke/ImageItem/TextItem`.
///
/// It's serialised as JSON's `<appSupport>/inklus/notebooks/<id>.json`. The notes are saved as
/// individual files at `notes/<id>.json`.
class Notebook {
  final String id;
  String title;

  /// Flow cover color (ARGB). null = no color assigned.
  int? colorValue;

  /// Fold style (simple, circle, waves, dotes, lines, custom).
  String coverStyle;

  /// Custom-style custom photo path.
  String? coverImagePath;

  /// Loretnote labels (for organization and filtering).
  List<String> tags;

  /// A list of notes that contains this notebook.
  final List<Note> notes;

  Notebook({
    required this.id,
    required this.title,
    this.colorValue,
    this.coverStyle = 'simple',
    this.coverImagePath,
    List<String>? tags,
    List<Note>? notes,
  })  : tags = tags ?? [],
        notes = notes ?? [];

  /// He creates an empty notebook with a blank note.
  factory Notebook.newBlank({String? id, String? title}) => Notebook(
        id: id ?? newId('nb'),
        title: title ?? 'Mi cuaderno',
        notes: [Note.newBlank()],
      );

  /// First note of the notebook (the one that will be opened by default).
  Note? get firstNote => notes.isEmpty ? null : notes.first;

  /// Last update date based on most recent note.
  DateTime get updatedAt {
    if (notes.isEmpty) return DateTime(2020);
    return notes
        .map((n) => n.updatedAt)
        .reduce((a, b) => a.isAfter(b) ? a : b);
  }

  /// The date of creation of the notebook (the oldest note).
  DateTime get createdAt {
    if (notes.isEmpty) return DateTime(2020);
    return notes
        .map((n) => n.createdAt)
        .reduce((a, b) => a.isBefore(b) ? a : b);
  }

  /// Create a Notebook from a JSON (individual file format).
  ///
  /// [loadedNotes] are the Note already loaded from your individual files. If they are not
  /// provided, an empty list (the call should load them) will be created.
  factory Notebook.fromJson(
    Map<String, dynamic> json, {
    List<Note>? loadedNotes,
  }) =>
      Notebook(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Mi cuaderno',
        colorValue: (json['color'] as num?)?.toInt(),
        coverStyle: json['coverStyle'] as String? ?? 'simple',
        coverImagePath: json['coverImagePath'] as String?,
        tags: (json['tags'] as List? ?? [])
            .map((t) => t as String)
            .toList(),
        notes: loadedNotes ?? [],
      );

  /// Serializes the Notebook to JSON.
  ///
  /// ** Do not include complete Notes **) only IDs. The Notes are saved as individual files to
  /// minimize the size of the notebook file and allow select sync by note.
  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'noteIds': notes.map((n) => n.id).toList(),
        if (colorValue != null) 'color': colorValue,
        if (coverStyle != 'simple') 'coverStyle': coverStyle,
        if (coverImagePath != null) 'coverImagePath': coverImagePath,
        if (tags.isNotEmpty) 'tags': tags,
      };

  /// Serializes the Notebook with the basic metadata of each note (for the index, without charging
  /// all contents).
  Map<String, dynamic> toIndexJson() => {
        'id': id,
        'title': title,
        'color': colorValue,
        'tags': tags,
        'noteCount': notes.length,
        'updatedAt': updatedAt.toIso8601String(),
      };
}
