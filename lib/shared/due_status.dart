import 'package:flutter/material.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/converters.dart';

enum DueStatus { overdue, dueSoon, ok, none }

/// Classifies a due date by calendar day, so an item due *today* reads as
/// "due soon" (not overdue) for the whole day regardless of the time-of-day
/// stored on the date.
DueStatus dueStatusFor(DateTime? nextDue, {int soonDays = 30}) {
  if (nextDue == null) return DueStatus.none;
  final today = dateOnly(DateTime.now());
  final due = dateOnly(nextDue);
  if (due.isBefore(today)) return DueStatus.overdue;
  if (due.difference(today).inDays <= soonDays) return DueStatus.dueSoon;
  return DueStatus.ok;
}

Color dueColor(DueStatus s, ColorScheme scheme) {
  switch (s) {
    case DueStatus.overdue:
      return AppTheme.statusColor(AppTheme.overdue, scheme.brightness);
    case DueStatus.dueSoon:
      return AppTheme.statusColor(AppTheme.due, scheme.brightness);
    case DueStatus.ok:
      return scheme.primary;
    case DueStatus.none:
      return scheme.outline;
  }
}

String dueLabel(DueStatus s) {
  switch (s) {
    case DueStatus.overdue:
      return 'Overdue';
    case DueStatus.dueSoon:
      return 'Due soon';
    case DueStatus.ok:
      return 'Up to date';
    case DueStatus.none:
      return '—';
  }
}

/// A human-friendly relative due phrase: "Overdue by 5 days", "Due today",
/// "Due tomorrow", "Due in 12 days". Falls back to "—" without a date.
String dueRelativeLabel(DateTime? nextDue) {
  if (nextDue == null) return '—';
  final today = dateOnly(DateTime.now());
  final due = dateOnly(nextDue);
  final days = due.difference(today).inDays;
  if (days < 0) {
    final late = -days;
    return late == 1 ? 'Overdue by 1 day' : 'Overdue by $late days';
  }
  if (days == 0) return 'Due today';
  if (days == 1) return 'Due tomorrow';
  return 'Due in $days days';
}
