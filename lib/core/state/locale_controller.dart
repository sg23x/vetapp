import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Holds the owner's chosen language and remembers it across launches.
///
/// Stored on the device rather than in Firestore: it is a display preference,
/// not personal data, so it needs no consent and works before sign-in.
class LocaleController extends ChangeNotifier {
  static const _key = 'app_locale';

  Locale? _locale;

  /// Null means "follow the device", which is what a first-time user gets —
  /// a Hindi phone opens the app in Hindi with no setting to find.
  Locale? get locale => _locale;

  String get languageCode => _locale?.languageCode ?? 'system';

  Future<void> load() async {
    try {
      final code = (await SharedPreferences.getInstance()).getString(_key);
      if (code != null && code != 'system') {
        _locale = Locale(code);
        notifyListeners();
      }
    } catch (_) {
      // Storage unavailable — fall back to the device language.
    }
  }

  Future<void> setLanguage(String code) async {
    _locale = code == 'system' ? null : Locale(code);
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(_key, code);
    } catch (_) {
      // The change still applies for this session.
    }
  }
}
