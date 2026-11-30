// SPDX-License-Identifier: GPL-3.0-or-later
import 'flashcard.dart';
import 'note.dart' show AudioRecording;
import 'page.dart';
import 'id.dart';

/// Full notebook: metadata and list of pages.
///
/// It's the JSON's drive that's been serialised for local saving and, if the user login, for backup
/// to Google Drive.
class Document {
  final String id;
  String title;
  DateTime createdAt;
  DateTime updatedAt;
  final List<Page> pages;

  /// Flow cover color (ARGB). null = no color assigned.
  int? colorValue;

  /// Loretnote labels (for organization and filtering).
  List<String> tags;

  /// (g) `recordings.json` from .inklus, not this JSON).
  List<AudioRecording> recordings;

  /// Study cards (they go in `flashcards.json` ).
  List<Flashcard> flashcards;

  Document({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.updatedAt,
    required this.pages,
    this.colorValue,
    List<String>? tags,
    List<AudioRecording>? recordings,
    List<Flashcard>? flashcards,
  })  : tags = tags ?? [],
        recordings = recordings ?? [],
        flashcards = flashcards ?? [];

  factory Document.newBlank({String? id, String? title}) => Document(
        id: id ?? newId('doc'),
        title: title ?? 'Mi cuaderno',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
        pages: [Page.blank()],
        colorValue: null,
        tags: [],
      );

  factory Document.fromJson(Map<String, dynamic> json) => Document(
        id: json['id'] as String,
        title: json['title'] as String? ?? 'Mi cuaderno',
        createdAt:
            DateTime.tryParse(json['createdAt'] as String? ?? '') ??
                DateTime.now(),
        updatedAt:
            DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
                DateTime.now(),
        pages: (json['pages'] as List? ?? [])
            .map((p) => Page.fromJson(p as Map<String, dynamic>))
            .toList(),
        colorValue: (json['color'] as num?)?.toInt(),
        tags: (json['tags'] as List? ?? [])
            .map((t) => t as String)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'pages': pages.map((p) => p.toJson()).toList(),
        if (colorValue != null) 'color': colorValue,
        if (tags.isNotEmpty) 'tags': tags,
      };
}
