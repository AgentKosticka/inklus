// SPDX-License-Identifier: GPL-3.0-or-later
import 'dart:ffi' show Abi;
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:inklus/constants.dart';
import 'package:inklus/services/update_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('isNewer Comparison of versions (with or without) with and with sufixes)', () {
    expect(UpdateService.isNewer('v1.11.0', '1.10.1'), isTrue);
    expect(UpdateService.isNewer('2.0.0', '1.10.9'), isTrue);
    expect(UpdateService.isNewer('1.10.1', '1.10.1'), isFalse);
    expect(UpdateService.isNewer('1.9.9', '1.10.0'), isFalse, reason: 'numérico, no texto');
    expect(UpdateService.isNewer('1.11', '1.10.5'), isTrue);
    expect(UpdateService.isNewer('2.0.0-beta', '1.10.1'), isTrue);
  });

  test('an update is the APK built for this device; the one for every device only as a fallback', () {
    final assets = [
      (name: 'app-release.apk', url: 'https://github.com/x/app-release.apk'),
      (name: 'app-arm64-v8a-release.apk', url: 'https://github.com/x/arm64.apk'),
      (name: 'app-armeabi-v7a-release.apk', url: 'https://github.com/x/arm.apk'),
      (name: 'app-x86_64-release.apk', url: 'https://github.com/x/x64.apk'),
    ];
    expect(UpdateService.assetFor(assets, android: true, abi: Abi.androidArm64), 'https://github.com/x/arm64.apk');
    expect(UpdateService.assetFor(assets, android: true, abi: Abi.androidArm), 'https://github.com/x/arm.apk');
    expect(UpdateService.assetFor(assets, android: true, abi: Abi.androidX64), 'https://github.com/x/x64.apk');
    // A processor without an APK of its own, or a release without the separate ones.
    expect(UpdateService.assetFor(assets, android: true, abi: Abi.androidRiscv64), 'https://github.com/x/app-release.apk');
    expect(
      UpdateService.assetFor(assets.take(1).toList(), android: true, abi: Abi.androidArm64),
      'https://github.com/x/app-release.apk',
    );
    expect(UpdateService.assetFor(const [], android: true, abi: Abi.androidArm64), isNull);
    // On a desktop the release page is shown instead.
    expect(UpdateService.assetFor(assets, android: false), isNull);
  });

  http.Client fake(String tag, {String host = 'github.com'}) => MockClient((req) async => http.Response(
      jsonEncode({
        'tag_name': tag,
        'html_url': 'https://$host/AgentKosticka/inklus/releases/tag/$tag',
        'assets': [],
      }),
      200));

  test('check: notice a new version once a day and respect how to rule out', () async {
    final info = await UpdateService.check(client: fake('v99.0.0'));
    expect(info?.version, '99.0.0');
    expect(await UpdateService.check(client: fake('v99.0.0')), isNull, reason: 'ya se miró hoy');
    await UpdateService.dismiss('99.0.0');
    expect(await UpdateService.check(force: true, client: fake('v99.0.0')), isNotNull, reason: 'a mano sí');
    SharedPreferences.setMockInitialValues({'update_dismissed': '99.0.0'});
    expect(await UpdateService.check(client: fake('v99.0.0')), isNull);
  });

  test('check: same version, turn off or link out of GitHub → nothing', () async {
    expect(await UpdateService.check(client: fake('v$kAppVersion')), isNull);
    expect(await UpdateService.check(force: true, client: fake('v99.0.0', host: 'evil.example')), isNull);
    SharedPreferences.setMockInitialValues({'update_check': false});
    expect(await UpdateService.check(client: fake('v99.0.0')), isNull);
  });
}
