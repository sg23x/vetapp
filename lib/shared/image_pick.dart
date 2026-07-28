import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';

class PickedImage {
  final Uint8List bytes;
  final String contentType;
  const PickedImage(this.bytes, this.contentType);
}

/// Picks an image from camera or gallery and returns its bytes + content type.
/// Bytes-based so it works on mobile and web alike.
Future<PickedImage?> pickImage({required ImageSource source}) async {
  final picker = ImagePicker();
  final x = await picker.pickImage(
    source: source,
    maxWidth: 1400,
    imageQuality: 85,
  );
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  final ct = x.mimeType ??
      (x.name.toLowerCase().endsWith('.png') ? 'image/png' : 'image/jpeg');
  return PickedImage(bytes, ct);
}
