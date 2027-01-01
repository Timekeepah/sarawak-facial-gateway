import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Resizes profile avatars to upright JPEG (`512 px` wide, quality 80, `<= 2 MB`).
class AvatarImageProcessor {
  const AvatarImageProcessor({
    this.targetWidth = 512,
    this.quality = 80,
    this.maxBytes = 2 * 1024 * 1024,
  });

  final int targetWidth;
  final int quality;
  final int maxBytes;

  Uint8List processToAvatarJpeg(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const FormatException('Could not read the selected image.');
    }

    var oriented = img.bakeOrientation(decoded);
    if (oriented.width > targetWidth) {
      oriented = img.copyResize(oriented, width: targetWidth);
    }

    var currentQuality = quality;
    while (currentQuality >= 40) {
      final encoded = Uint8List.fromList(
        img.encodeJpg(oriented, quality: currentQuality),
      );
      if (encoded.length <= maxBytes) {
        return encoded;
      }
      currentQuality -= 10;
    }

    throw StateError('Image exceeds the 2 MB avatar limit even after resize.');
  }
}
