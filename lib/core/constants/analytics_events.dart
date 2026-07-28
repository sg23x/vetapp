/// Firebase Analytics event names (spec section 8).
/// These must fire from launch — they are how the business measures v1.
class AnalyticsEvents {
  static const appOpen = 'app_open';
  static const petAdded = 'pet_added';
  static const healthRecordViewed = 'health_record_viewed';
  static const petIdViewed = 'pet_id_viewed';
  static const petIdShared = 'pet_id_shared';
  static const petIdDownloaded = 'pet_id_downloaded';
  static const pdfDownloaded = 'pdf_downloaded';
  static const reminderNotificationReceived = 'reminder_notification_received';
  static const reminderNotificationTapped = 'reminder_notification_tapped';
  static const oldReportUploaded = 'old_report_uploaded';

  // v1.1 addendum
  static const appointmentRequested = 'appointment_requested';
  static const appointmentConfirmed = 'appointment_confirmed';
  static const teleconsultLinkOpened = 'teleconsult_link_opened';
  static const teleconsultCompleted = 'teleconsult_completed';
  static const secondOpinionRequested = 'second_opinion_requested';
  static const secondOpinionCompleted = 'second_opinion_completed';
  static const ownerWeightLogged = 'owner_weight_logged';
  static const ownerVaccinationLogged = 'owner_vaccination_logged';
  static const ownerDewormingLogged = 'owner_deworming_logged';
  static const ownerMedicationLogged = 'owner_medication_logged';
  static const ownerEntryVerified = 'owner_entry_verified';
  static const visitReminderTapped = 'visit_reminder_tapped';
}
