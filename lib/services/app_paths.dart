// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'file_utils.dart';

/// Data routes from the app. ** Unite source ** of `<appSupport>/inklus` and its subfolders: No
/// service will be built again by hand.
///
/// ```
/// inklus/
///   index.json notebooks / _ note / _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _
///   _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _
///   _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _
///   _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _
///   _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _
///   _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _StorageService) images / · restored /
///   < id > / · pdf_imports/ (images) templates / _ BAR _ stats.json · reminders.json ·
///   calendar.json …
/// ```
abstract final class AppPaths {
  static Directory? _rootOverride;

  /// Retirement kit for tests (null = actual).
  @visibleForTesting
  static set rootOverride(Directory? dir) => _rootOverride = dir;

  /// `<appSupport>/inklus`, creada si no existe.
  static Future<Directory> root() async {
    final override = _rootOverride;
    if (override != null) return override;
    final support = await getApplicationSupportDirectory();
    final dir = Directory('${support.path}/inklus');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// Subfolder [relative] from the root, created if it doesn't exist.
  static Future<Directory> dir(String relative) async {
    final dir = Directory('${(await root()).path}/$relative');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  /// File [name] at the root (do not believe).
  static Future<File> file(String name) async => File('${(await root()).path}/$name');

  static Future<Directory> images() => dir('images');
  static Future<Directory> audio(String noteId) => dir('audio/${safeFileName(noteId) ?? '_'}');
  static Future<Directory> pdfImports() => dir('pdf_imports');
  static Future<Directory> templates() => dir('templates');
  static Future<Directory> exports() => dir('exports');

  /// Images from an `.inklus` imported or restored.
  static Future<Directory> restored(String id) => dir('restored/$id');
}
