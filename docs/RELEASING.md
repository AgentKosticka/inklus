# Publishing a release

Inklus distributes signed Android APKs, an Android App Bundle, and Linux packages through GitHub Releases under GPL-3.0-or-later.

## Prepare the version

1. Run `flutter analyze`, `flutter test`, and `flutter test integration_test -d linux`. Follow the tablet checks in [Device testing](testing.md).
2. Update `version: X.Y.Z+N` in `pubspec.yaml`. Increase the Android build number `N` and set `kAppVersion` in `lib/constants.dart` to the same public version. The version test checks these values.
3. Add a matching `## [X.Y.Z]` section to `CHANGELOG.md`. CI copies that section into the release notes. Update the roadmap if the project status has changed.

## Publish

Run **CI — Inklus** manually on `main`, or push the matching version tag:

```sh
git tag vX.Y.Z
git push origin vX.Y.Z
```

The workflow checks the tag against the app version, builds the packages, and publishes the release. A regular push to main runs the checks and builds.

## Android signing

Keep a private backup of the keystore. Android requires the same signing identity for in-place updates. Configure the repository’s Actions secrets: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD`.

For local signed builds, configure `android/key.properties`. Without it, local release builds use debug signing. Keep keystores, passwords, and client secrets out of version control.

## Google sign-in and Drive

Register the SHA-1 fingerprints of both debug and release certificates in the Android OAuth client in Google Cloud. Use `keytool -list` to inspect the public fingerprints. For public use, publish the consent screen and supply the [privacy policy](privacy.md). Testing-mode limits include 100 test users and seven-day tokens.

After publishing, download the signed APK and test installation, opening a notebook, handwriting, and export on a clean device.
