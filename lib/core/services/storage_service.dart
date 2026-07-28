import 'dart:async';
import 'dart:typed_data';
import 'package:firebase_storage/firebase_storage.dart';

import '../constants/features.dart';

/// Uploads to Firebase Storage. Bytes-only API so it works identically on
/// mobile and web (no dart:io).
class StorageService {
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Fail fast instead of hanging forever if the bucket is unreachable or not
  // yet provisioned.
  static const _timeout = Duration(seconds: 45);

  Future<String> _put(Reference ref, Uint8List bytes, String contentType) async {
    // Backstop: refuse immediately when uploads are disabled, so no caller can
    // hang waiting on a bucket that isn't provisioned.
    if (!kUploadsEnabled) {
      throw Exception(kUploadsDisabledMessage);
    }
    try {
      await ref
          .putData(bytes, SettableMetadata(contentType: contentType))
          .timeout(_timeout);
      return await ref.getDownloadURL().timeout(_timeout);
    } on TimeoutException {
      throw Exception(
          'Upload timed out. Check your connection and that Firebase '
          'Storage is set up for this project.');
    }
  }

  Future<String> uploadPetPhoto({
    required String petId,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) {
    final ext = contentType.contains('png') ? 'png' : 'jpg';
    final ref = _storage.ref(
      'pet_photos/$petId/photo_${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    return _put(ref, bytes, contentType);
  }

  Future<String> uploadReport({
    required String petId,
    required String filename,
    required Uint8List bytes,
    required String contentType,
  }) {
    final safe = filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    final ref = _storage.ref(
      'reports/$petId/${DateTime.now().millisecondsSinceEpoch}_$safe',
    );
    return _put(ref, bytes, contentType);
  }
}
