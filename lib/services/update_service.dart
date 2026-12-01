// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ffi' show Abi;
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../constants.dart';

/// Reg more new published version than put up.
class UpdateInfo {
  final String version; // sin la «v» del tag
  final String downloadUrl; // APK for this variant or the release page.
  const UpdateInfo(this.version, this.downloadUrl);
}

/// A new version of the text and a new version of the text and its latest release from GitHub (the
/// app is distributed by GitHub Returns). No account and no data: only a public PET. It's turned
/// off in Configure or while compiling with `--dart-define=INKLUS_NO_UPDATE_CHECK=true` (stores as
/// F-Droid).
abstract final class UpdateService {
  static const _latestUrl = 'https://api.github.com/repos/AgentKosticka/inklus/releases/latest';
  static const _prefEnabled = 'update_check';
  static const _prefLastCheck = 'update_last_check';
  static const _prefDismissed = 'update_dismissed';

  static const bool available = !bool.fromEnvironment('INKLUS_NO_UPDATE_CHECK');

  static Future<bool> isEnabled() async =>
      available && ((await SharedPreferences.getInstance()).getBool(_prefEnabled) ?? true);

  static Future<void> setEnabled(bool on) async =>
      (await SharedPreferences.getInstance()).setBool(_prefEnabled, on);

  /// true si [remote] (p. ej. «1.11.0» o «v1.11.0») es posterior a [local].
  static bool isNewer(String remote, String local) {
    List<int> parts(String v) => [
          for (final p in v.replaceFirst(RegExp('^v'), '').split('-').first.split('.'))
            int.tryParse(p) ?? 0,
        ];
    final r = parts(remote), l = parts(local);
    for (var i = 0; i < 3; i++) {
      final a = i < r.length ? r[i] : 0, b = i < l.length ? l[i] : 0;
      if (a != b) return a > b;
    }
    return false;
  }

  /// Reprint file that corresponds to this installation.
  @visibleForTesting
  static String? assetFor(
    List<({String name, String url})> assets, {
    required bool android,
    Abi? abi,
  }) {
    if (!android) return null; // Desktop uses the release page for AppImage, DEB, and tar downloads.
    // The APK built for this device's processor: the one for every processor carries each
    // native library several times over and is more than twice the size. That one is only the
    // fallback, for a processor no separate APK is built for.
    final own = switch (abi ?? Abi.current()) {
      Abi.androidArm64 => 'app-arm64-v8a-release.apk',
      Abi.androidArm => 'app-armeabi-v7a-release.apk',
      Abi.androidX64 => 'app-x86_64-release.apk',
      _ => null,
    };
    for (final wanted in [?own, 'app-release.apk']) {
      for (final a in assets) {
        if (a.name == wanted) return a.url;
      }
    }
    return null;
  }

  /// Consultation GitHub. [force] He ignores the once a day and the download. null = there's
  /// nothing new (or cannot be checked).
  static Future<UpdateInfo?> check({bool force = false, http.Client? client}) async {
    if (!available) return null;
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().millisecondsSinceEpoch;
    if (!force) {
      if (!(prefs.getBool(_prefEnabled) ?? true)) return null;
      final last = prefs.getInt(_prefLastCheck) ?? 0;
      if (now - last < Duration.millisecondsPerDay) return null;
    }
    final c = client ?? http.Client();
    try {
      final res = await c
          .get(Uri.parse(_latestUrl), headers: {
            'Accept': 'application/vnd.github+json',
            'User-Agent': 'Inklus',
          })
          .timeout(const Duration(seconds: 15));
      if (res.statusCode != 200) return null;
      await prefs.setInt(_prefLastCheck, now);
      final json = jsonDecode(res.body) as Map<String, dynamic>;
      if (json['draft'] == true || json['prerelease'] == true) return null;
      final tag = (json['tag_name'] as String? ?? '').replaceFirst(RegExp('^v'), '');
      if (!isNewer(tag, kAppVersion)) return null;
      if (!force && prefs.getString(_prefDismissed) == tag) return null;
      final assets = [
        for (final a in json['assets'] as List? ?? const [])
          if (a is Map<String, dynamic>)
            (name: a['name'] as String? ?? '', url: a['browser_download_url'] as String? ?? ''),
      ];
      final page = json['html_url'] as String? ?? '$kSourceCodeUrl/releases/latest';
      final url = assetFor(assets, android: Platform.isAndroid) ?? page;
      // Just links to GitHub: The answer should be unable to send somewhere else.
      final host = Uri.tryParse(url)?.host ?? '';
      if (host != 'github.com' && !host.endsWith('.github.com')) return null;
      return UpdateInfo(tag, url);
    } catch (e) {
      debugPrint('UpdateService.check: $e');
      return null;
    } finally {
      if (client == null) c.close();
    }
  }

  /// The user closed the notice of [version]: does not show itself again.
  static Future<void> dismiss(String version) async =>
      (await SharedPreferences.getInstance()).setString(_prefDismissed, version);
}
