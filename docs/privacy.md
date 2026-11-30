# Inklus privacy policy

Last updated September 27, 2026.

Inklus is a free, open-source handwriting app. It has no Inklus accounts, servers, ads, analytics, or paid features. Inklus does not sell your data.

## Local storage

Notebooks, notes, pages, ink strokes, inserted images, templates, tags, reminders, writing statistics, and version history live in the app’s private `inklus/` folder. Uninstalling the app removes these files. You can export a full backup from Settings.

## Optional Google Drive backup

When you connect Google Drive in Settings, Inklus uses your email address to show which account is connected. Inklus does not store that address on a server. The app requests the `drive.file` permission to manage the files it creates in your Drive. It stores one `.inklus` file per note in the Inklus folder. You can encrypt backups on your device with AES-256-GCM before upload. The password stays on the device.

You can disconnect your account in Settings and delete the Inklus folder from Drive. Google handles these files under its privacy policy. Inklus’s use and transfer of information received from Google APIs follows the Google API Services User Data Policy, including its Limited Use requirements. [Google privacy policy](https://policies.google.com/privacy) · [Google API Services User Data Policy](https://developers.google.com/terms/api-services-user-data-policy)

## Handwriting recognition

Google ML Kit runs handwriting conversion and indexing on your device. It downloads the language model from Google on first use. Under its terms, ML Kit may send Google technical usage and performance metrics. Those metrics exclude your strokes and page contents. [ML Kit terms](https://developers.google.com/ml-kit/terms)

## Marketplace and update checks

The marketplace downloads its catalog and free packs from jsDelivr, which serves files from the public GitHub marketplace repository. The CDN receives your IP address when you download files.

If update notifications are enabled, Inklus checks GitHub’s public API once a day. GitHub receives the IP address used for the request. Inklus downloads an installer only when you request it. You can change update notifications in Settings.

## Audio, error logs, and Android permissions

Android requests microphone access when you first record audio. Inklus uses the microphone while recording and stores audio inside the note. Recordings travel with exported notes and with backups you choose to send to Drive.

The error log stays on your device. You can review and share it from Settings. Internet access supports Drive, the marketplace, language model downloads, and update checks. Imports and exports use files you select through Android’s system picker.

## Children, changes, and contact

Inklus does not collect personal data and is suitable for all ages. Google’s age requirements apply to Google sign-in. Changes to this policy appear in the repository history. [Contact the project](https://github.com/AgentKosticka/inklus/issues)
