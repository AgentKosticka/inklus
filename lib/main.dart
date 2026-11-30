// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'ui/notebook_library.dart' show launchFiles;
import 'services/error_log.dart';

void main(List<String> args) {
  launchFiles = args.where((a) => a.toLowerCase().endsWith('.inklus')).toList();
  // All (binding + runApp) within the same area to avoid Flutter's "Zone mismatch" notice.
  runZonedGuarded(
    () {
      WidgetsFlutterBinding.ensureInitialized();

      // Founding errors: default report (Red screen debug, log release) + local registration (see
      // ErrorLogand never leave the device unless the user shares).
      FlutterError.onError = (details) {
        FlutterError.presentError(details);
        ErrorLog.record(details.exception, details.stack,
            context: details.context?.toDescription());
      };
      // Asincer engine / plugin errors.
      PlatformDispatcher.instance.onError = (error, stack) {
        ErrorLog.record(error, stack, context: 'plataforma');
        return true;
      };

      runApp(const InklusApp());
    },
    (error, stackTrace) {
      debugPrint('Uncaught exception: $error');
      debugPrintStack(stackTrace: stackTrace);
      ErrorLog.record(error, stackTrace);
    },
  );
}
