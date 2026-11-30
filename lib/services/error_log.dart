// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../constants.dart';
import 'app_paths.dart';
import 'file_utils.dart';

/// Reg ** local ** of uncaught errors.
///
/// Replace a service with * crash reporting *: nothing goes out of the device unless the user
/// shares the registration by hand (Setup → "Reg of errors"). Thus an error can be diagnosed
/// without analytics or third party accounts.
abstract final class ErrorLog {
  static const _fileName = 'errors.log';

  /// Maximum size: after passing this figure, the most recent half remains.
  static const maxBytes = 256 * 1024;

  static final SerialQueue _queue = SerialQueue();

  /// Record file (null in tests, where you can replace).
  @visibleForTesting
  static Future<File> Function() fileProvider = () => AppPaths.file(_fileName);

  /// Add an error with his trace. He never throws: a failure to register should have been an issue.
  static Future<void> record(Object error, StackTrace? stack, {String? context}) {
    final entry = StringBuffer()
      ..writeln('=== ${DateTime.now().toIso8601String()} · Inklus $kAppVersion'
          ' · ${Platform.operatingSystem}${context == null ? '' : ' · $context'}')
      ..writeln(error)
      ..writeln(_trim(stack));
    return _queue.run(() async {
      try {
        final file = await fileProvider();
        var text = await file.exists() ? await file.readAsString() : '';
        text += entry.toString();
        if (text.length > maxBytes) {
          // Cut by an entrance start so as to leave no half-traces.
          final cut = text.indexOf('=== ', text.length - maxBytes ~/ 2);
          text = cut < 0 ? text.substring(text.length - maxBytes ~/ 2) : text.substring(cut);
        }
        await writeAtomic(file, text);
      } catch (e) {
        debugPrint('ErrorLog.record: $e');
      }
    });
  }

  /// Full content (') if there are no mistakes).
  static Future<String> read() async {
    final file = await fileProvider();
    return await file.exists() ? file.readAsString() : '';
  }

  /// Number of errors registered.
  static Future<int> count() async => '=== '.allMatches(await read()).length;

  static Future<void> clear() => _queue.run(() async {
        final file = await fileProvider();
        if (await file.exists()) await file.delete();
      });

  /// First lines of the trace (useful to diagnose).
  static String _trim(StackTrace? stack) {
    if (stack == null) return '';
    final lines = stack.toString().split('\n');
    return lines.take(25).join('\n');
  }
}
