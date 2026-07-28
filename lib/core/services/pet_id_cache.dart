import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

/// Caches Digital Pet ID card data locally so the card renders fully offline
/// (spec 5.8 / 7.2). The QR itself is regenerated on-device from the cached
/// shareId, so no image bytes need to be stored.
class PetIdCache {
  static const _prefix = 'pet_id_card_';

  Future<void> save(String petId, Map<String, dynamic> cardData) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('$_prefix$petId', jsonEncode(cardData));
  }

  Future<Map<String, dynamic>?> load(String petId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString('$_prefix$petId');
    if (raw == null) return null;
    try {
      return jsonDecode(raw) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<void> clear(String petId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('$_prefix$petId');
  }
}
