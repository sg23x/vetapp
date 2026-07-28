import 'package:firebase_analytics/firebase_analytics.dart';

/// Thin wrapper over Firebase Analytics. Event names live in AnalyticsEvents.
class AnalyticsService {
  final FirebaseAnalytics _analytics = FirebaseAnalytics.instance;

  FirebaseAnalytics get instance => _analytics;

  FirebaseAnalyticsObserver get navigatorObserver =>
      FirebaseAnalyticsObserver(analytics: _analytics);

  Future<void> log(String name, [Map<String, Object>? params]) async {
    // Never let analytics failures break a user flow.
    try {
      await _analytics.logEvent(name: name, parameters: params);
    } catch (_) {/* swallow */}
  }

  Future<void> setUser(String? uid) async {
    try {
      await _analytics.setUserId(id: uid);
    } catch (_) {/* swallow */}
  }
}
