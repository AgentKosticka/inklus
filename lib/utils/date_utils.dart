// SPDX-License-Identifier: GPL-3.0-or-later
// ============================================================================
// Utilidades de formateo de fechas (textos traducidos con AppLocalizations)
// ============================================================================
import '../l10n/l10n.dart';

/// Legible age of a date: "now," "5 min ago," "3 h ago," "2 d ago" or "dd / mm / aa" (≥ 7 days).
String relativeTime(AppLocalizations l10n, DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return l10n.timeNow;
  if (diff.inMinutes < 60) return l10n.timeMinAgo(diff.inMinutes);
  if (diff.inHours < 24) return l10n.timeHoursAgo(diff.inHours);
  if (diff.inDays < 7) return l10n.timeDaysAgo(diff.inDays);
  return _date(time);
}

/// Just as [relativeTime] but for bin elements.
String deletedAgo(AppLocalizations l10n, DateTime time) {
  final diff = DateTime.now().difference(time);
  if (diff.inMinutes < 1) return l10n.timeDeletedNow;
  if (diff.inMinutes < 60) return l10n.timeDeletedMin(diff.inMinutes);
  if (diff.inHours < 24) return l10n.timeDeletedHours(diff.inHours);
  if (diff.inDays < 7) return l10n.timeDeletedDays(diff.inDays);
  return l10n.timeDeletedOn(_date(time));
}

String _date(DateTime time) {
  final t = time.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(t.day)}/${two(t.month)}/${t.year}';
}
