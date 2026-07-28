import 'package:cloud_firestore/cloud_firestore.dart';

/// Safely convert a Firestore value (Timestamp / DateTime / int millis / ISO
/// string) into a [DateTime]. Returns null when the value is missing/unparseable.
DateTime? tsToDate(dynamic v) {
  if (v == null) return null;
  if (v is Timestamp) return v.toDate();
  if (v is DateTime) return v;
  if (v is int) return DateTime.fromMillisecondsSinceEpoch(v);
  if (v is String) return DateTime.tryParse(v);
  return null;
}

/// Convert a [DateTime] to a Firestore [Timestamp] (null-safe).
Timestamp? dateToTs(DateTime? d) => d == null ? null : Timestamp.fromDate(d);

/// Normalize a date to midnight (used for date-only fields like dob / dateGiven).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);
