// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'file_utils.dart';
import 'app_paths.dart';

/// Linkage between a notebook and a calendar event.
class CalendarLink {
  final String documentId;
  final String documentTitle;
  final String? eventTitle;
  final DateTime? eventDate;
  final String? calendarId;

  const CalendarLink({
    required this.documentId,
    required this.documentTitle,
    this.eventTitle,
    this.eventDate,
    this.calendarId,
  });

  factory CalendarLink.fromJson(Map<String, dynamic> json) => CalendarLink(
        documentId: json['docId'] as String,
        documentTitle: json['docTitle'] as String? ?? '',
        eventTitle: json['eventTitle'] as String?,
        eventDate: json['eventDate'] != null
            ? DateTime.tryParse(json['eventDate'] as String)
            : null,
        calendarId: json['calendarId'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'docId': documentId,
        'docTitle': documentTitle,
        if (eventTitle != null) 'eventTitle': eventTitle,
        if (eventDate != null) 'eventDate': eventDate!.toIso8601String(),
        if (calendarId != null) 'calendarId': calendarId,
      };
}

/// The integration service with a calendar.
///
/// It links notebooks to events from the device's calendar. Since you cannot access the native
/// calendar without plate channels, this service keeps a local record of links. The user can create
/// preset notebooks for events.
class CalendarService {
  static const _fileName = 'calendar_links.json';
  List<CalendarLink> _links = [];

  Future<File> _file() async {
    return AppPaths.file(_fileName);
  }

  /// Loads links from disc.
  Future<void> load() async {
    try {
      final f = await _file();
      if (!await f.exists()) return;
      final raw = await f.readAsString();
      if (raw.trim().isEmpty) return;
      final list = jsonDecode(raw) as List;
      _links = list
          .map((e) => CalendarLink.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (e) {
      debugPrint('CalendarService.load: $e');
    }
  }

  Future<void> _save() async {
    try {
      final f = await _file();
      await f.parent.create(recursive: true);
      await writeAtomic(f, jsonEncode(_links.map((l) => l.toJson()).toList()));
    } catch (e) {
      debugPrint('CalendarService._save: $e');
    }
  }

  /// All links.
  List<CalendarLink> get links => List.unmodifiable(_links);

  /// Linkage of a specific notebook.
  CalendarLink? linkForDocument(String documentId) {
    for (final l in _links) {
      if (l.documentId == documentId) return l;
    }
    return null;
  }

  /// It creates a link.
  Future<void> link({
    required String documentId,
    required String documentTitle,
    String? eventTitle,
    DateTime? eventDate,
    String? calendarId,
  }) async {
    // Remove earlier link from same notebook.
    _links.removeWhere((l) => l.documentId == documentId);
    _links.add(CalendarLink(
      documentId: documentId,
      documentTitle: documentTitle,
      eventTitle: eventTitle,
      eventDate: eventDate,
      calendarId: calendarId,
    ));
    await _save();
  }

  /// Eliminates a link.
  Future<void> unlink(String documentId) async {
    _links.removeWhere((l) => l.documentId == documentId);
    await _save();
  }

  /// Predefined names for common events.
  static const eventPresets = [
    'Reunión de trabajo',
    'Clase / Curso',
    'Sesión de estudio',
    'Conferencia',
    'Taller',
    'Entrevista',
    'Revisión de proyecto',
    'Nota del día',
  ];
}
