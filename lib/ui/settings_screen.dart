// SPDX-License-Identifier: GPL-3.0-or-later
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/update_service.dart';

import '../constants.dart';
import '../services/low_power_mode.dart';
import '../services/app_errors.dart';
import '../services/error_log.dart';
import '../services/import_service.dart';
import '../services/model_downloads.dart';
import '../services/ocr_service.dart';
import '../services/storage_service.dart';
import 'widgets/model_downloads_sheet.dart';
import '../l10n/l10n.dart';
import '../theme_controller.dart';
import 'reminder_screen.dart';
import 'theme/inklus_colors.dart';
import 'theme/tokens.dart';
import 'trash_screen.dart';
import 'widgets/dialogs.dart';
import 'widgets/page_scaffold.dart';
import 'writing_stats_screen.dart';

/// App settings: looks, copies / files, tools and "about."
class SettingsScreen extends StatefulWidget {
  /// It's preserved by compatibility and the topic's currently chosen with a clear / dark / system
  /// selector ([ThemeModeController]).
  final VoidCallback? onToggleTheme;

  const SettingsScreen({super.key, this.onToggleTheme});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _storage = StorageService.instance;
  bool _busy = false;

  // ---------------------------------------------------------------------------
  // UI
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return InklusPage(
      title: context.l10n.settingsTitle,
      subtitle: context.l10n.settingsSubtitle(kAppVersion),
      maxWidth: 820,
      slivers: [
        SliverList.list(
          children: [
            SectionLabel(context.l10n.settingsSectionAppearance),
            SectionCard(children: [
              _themeTile(),
              ValueListenableBuilder<bool>(
                valueListenable: LowPowerMode.enabled,
                builder: (context, on, _) => SwitchListTile(
                  secondary: const IconBadge(icon: Icons.battery_saver_outlined),
                  title: Text(context.l10n.settingsLowPowerTitle),
                  subtitle: Text(context.l10n.settingsLowPowerSubtitle),
                  value: on,
                  onChanged: LowPowerMode.set,
                ),
              ),
            ]),
            SectionLabel(context.l10n.settingsSectionFiles),
            SectionCard(
              children: [
                SettingsTile(
                  icon: Icons.file_download_outlined,
                  title: context.l10n.settingsImportTitle,
                  subtitle: context.l10n.settingsImportSubtitle,
                  onTap: _busy ? null : _import,
                ),
                SettingsTile(
                  icon: Icons.inventory_2_outlined,
                  title: context.l10n.settingsExportTitle,
                  subtitle: context.l10n.settingsExportSubtitle,
                  onTap: _busy ? null : _exportAll,
                ),
                SettingsTile(
                  icon: Icons.save_outlined,
                  title: context.l10n.settingsAutosaveTitle,
                  subtitle: context.l10n.settingsAutosaveSubtitle,
                ),
              ],
            ),
            SectionLabel(context.l10n.settingsSectionTools),
            SectionCard(
              children: [
                SettingsTile(
                  icon: Icons.insights_outlined,
                  title: context.l10n.settingsStatsTitle,
                  subtitle: context.l10n.settingsStatsSubtitle,
                  onTap: () => _push(const WritingStatsScreen()),
                ),
                SettingsTile(
                  icon: Icons.alarm_outlined,
                  title: context.l10n.settingsRemindersTitle,
                  subtitle: context.l10n.settingsRemindersSubtitle,
                  onTap: () => _push(const ReminderScreen()),
                ),
                SettingsTile(
                  icon: Icons.delete_outline,
                  title: context.l10n.settingsTrashTitle,
                  subtitle: context.l10n.settingsTrashSubtitle,
                  onTap: () => _push(TrashScreen(storage: _storage)),
                ),
              ],
            ),
            SectionLabel(context.l10n.settingsSectionAbout),
            SectionCard(
              children: [
                SettingsTile(
                  icon: Icons.edit_outlined,
                  title: 'Inklus $kAppVersion',
                  subtitle: context.l10n.settingsAppTagline,
                ),
                if (UpdateService.available) ...[
                  FutureBuilder<bool>(
                    future: UpdateService.isEnabled(),
                    builder: (context, snap) => SwitchListTile(
                      secondary: const IconBadge(icon: Icons.system_update_outlined),
                      title: Text(context.l10n.updateAutoTitle),
                      subtitle: Text(context.l10n.updateAutoSubtitle),
                      value: snap.data ?? true,
                      onChanged: (v) async {
                        await UpdateService.setEnabled(v);
                        setState(() {});
                      },
                    ),
                  ),
                  SettingsTile(
                    icon: Icons.refresh,
                    title: context.l10n.updateCheckNow,
                    onTap: _busy ? null : _checkUpdatesNow,
                  ),
                ],
                SettingsTile(
                  icon: Icons.favorite_outline,
                  accent: context.inklus.danger,
                  title: context.l10n.settingsFreeTitle,
                  subtitle: context.l10n.settingsFreeSubtitle,
                ),
                SettingsTile(
                  icon: Icons.privacy_tip_outlined,
                  title: context.l10n.settingsPrivacyTitle,
                  subtitle: context.l10n.settingsPrivacySubtitle,
                  onTap: () => _open(kPrivacyPolicyUrl),
                ),
                SettingsTile(
                  icon: Icons.code,
                  title: context.l10n.settingsSourceTitle,
                  subtitle: context.l10n.settingsSourceSubtitle,
                  onTap: () => _open(kSourceCodeUrl),
                ),
                if (OcrService.isSupported)
                  SettingsTile(
                    icon: Icons.download_outlined,
                    title: context.l10n.mdlTitle,
                    subtitle: '${context.l10n.mdlHandwriting} · ${context.l10n.mdlMath}',
                    onTap: () async {
                      await ModelDownloads.instance.load();
                      if (context.mounted) await showModelDownloads(context);
                    },
                  ),
                SettingsTile(
                  icon: Icons.bug_report_outlined,
                  title: context.l10n.settingsErrorLogTitle,
                  subtitle: context.l10n.settingsErrorLogSubtitle,
                  onTap: _showErrorLog,
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _themeTile() => ValueListenableBuilder<ThemeMode>(
        valueListenable: ThemeModeController.mode,
        builder: (context, mode, _) => Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          // Wrap: with large text the selector goes down to another line rather than get out.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Spacing.lg,
            runSpacing: Spacing.md,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconBadge(icon: context.isDark ? Icons.dark_mode_outlined : Icons.light_mode_outlined),
                  const SizedBox(width: Spacing.lg),
                  Text(context.l10n.settingsTheme, style: context.text.titleMedium),
                ],
              ),
              SegmentedButton<ThemeMode>(
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                      value: ThemeMode.light, icon: const Icon(Icons.light_mode_outlined), label: Text(context.l10n.settingsThemeLight)),
                  ButtonSegment(
                      value: ThemeMode.dark, icon: const Icon(Icons.dark_mode_outlined), label: Text(context.l10n.settingsThemeDark)),
                  ButtonSegment(
                      value: ThemeMode.system,
                      icon: const Icon(Icons.brightness_auto_outlined),
                      label: Text(context.l10n.settingsThemeSystem)),
                ],
                selected: {mode},
                onSelectionChanged: (v) => ThemeModeController.set(v.first),
              ),
            ],
          ),
        ),
      );

  // ---------------------------------------------------------------------------
  // Acciones
  // ---------------------------------------------------------------------------

  void _push(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  /// Executed [task] tipping his card as busy and warning about his error.
  Future<void> _run(Future<void> Function() task) async {
    setState(() => _busy = true);
    try {
      await task();
    } catch (e) {
      if (mounted) _snack(userError(context.l10n, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _import() async {
    final bytes = await ImportService.pickFile();
    if (bytes == null || !mounted) return;
    final l10n = context.l10n;
    await _run(() async {
      final result = await runWithLoading(context, () => ImportService.importBytes(bytes));
      _snack(result.message(l10n));
    });
  }

  Future<void> _exportAll() => _run(() async {
        final l10n = context.l10n;
        final bytes = await _storage.exportFullBackup();
        final stamp = DateTime.now().toIso8601String().substring(0, 10);
        final saved = await FilePicker.saveFile(
          dialogTitle: l10n.backupSaveTitle,
          fileName: 'inklus_respaldo_$stamp.zip',
          bytes: bytes,
        );
        if (saved != null) _snack(l10n.backupSaved);
      });

  Future<void> _checkUpdatesNow() async {
    final l10n = context.l10n;
    setState(() => _busy = true);
    final info = await UpdateService.check(force: true);
    if (!mounted) return;
    setState(() => _busy = false);
    if (info == null) {
      _snack(l10n.updateNone(kAppVersion));
      return;
    }
    final go = await showConfirmDialog(
      context,
      title: l10n.updateAvailable(info.version),
      message: l10n.updateBody,
      confirmLabel: l10n.updateDownload,
    );
    if (go) await _open(info.downloadUrl);
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) _snack(context.l10n.settingsOpenFailed(url));
  }

  Future<void> _showErrorLog() async {
    final count = await ErrorLog.count();
    if (!mounted) return;
    if (count == 0) {
      _snack(context.l10n.settingsErrorLogEmpty);
      return;
    }
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetHeader(
              icon: Icons.bug_report_outlined,
              title: context.l10n.settingsErrorLogTitle,
              subtitle: context.l10n.settingsErrorLogCount(count),
            ),
            ListTile(
              leading: const Icon(Icons.share_outlined),
              title: Text(context.l10n.commonShare),
              subtitle: Text(context.l10n.settingsErrorLogShareSubtitle),
              onTap: () => Navigator.pop(context, 'share'),
            ),
            ListTile(
              leading: Icon(Icons.delete_outline, color: context.inklus.danger),
              title: Text(context.l10n.settingsErrorLogClear),
              onTap: () => Navigator.pop(context, 'clear'),
            ),
            const SizedBox(height: Spacing.sm),
          ],
        ),
      ),
    );
    if (!mounted) return;
    final l10n = context.l10n;
    switch (action) {
      case 'share':
        await SharePlus.instance.share(ShareParams(
          text: await ErrorLog.read(),
          subject: l10n.settingsErrorLogSubject(kAppVersion),
        ));
      case 'clear':
        await ErrorLog.clear();
        _snack(l10n.settingsErrorLogCleared);
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    showSnack(context, msg);
  }
}
