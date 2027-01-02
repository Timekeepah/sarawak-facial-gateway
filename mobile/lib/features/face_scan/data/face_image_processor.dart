import 'dart:typed_data';

import 'package:image/image.dart' as img;

/// Prepares live camera frames in memory as upright JPEGs of at most 400 KB.
///
/// Frames are never written to disk (CONTRACT.md section 6.1 & 6.4).
class FaceImageProcessor {
  const FaceImageProcessor({
    this.maxWidth = 640,
    this.maxHeight = 480,
    this.maxBytes = 400 * 1024,
    this.initialQuality = 80,
  });

  final int maxWidth;
  final int maxHeight;
  final int maxBytes;
  final int initialQuality;

  /// Decodes [rawBytes], bakes EXIF orientation so the image is upright,
  /// scales down within [maxWidth] x [maxHeight], and encodes as JPEG `<= maxBytes`.
  Uint8List processToUprightJpeg(Uint8List rawBytes) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) {
      throw const FormatException('Unable to decode camera image bytes.');
    }

    var oriented = img.bakeOrientation(decoded);
    oriented = _resizeWithinBounds(oriented, maxWidth, maxHeight);

    var quality = initialQuality;
    while (quality >= 35) {
      final encoded = Uint8List.fromList(
        img.encodeJpg(oriented, quality: quality),
      );
      if (encoded.length <= maxBytes) {
        return encoded;
      }
      quality -= 10;
    }

    // As a final fallback for extremely noisy images, shrink dimensions further.
    var width = (oriented.width * 0.75).round();
    var height = (oriented.height * 0.75).round();
    while (width >= 160 && height >= 120) {
      final smaller = img.copyResize(oriented, width: width, height: height);
      final encoded = Uint8List.fromList(img.encodeJpg(smaller, quality: 55));
      if (encoded.length <= maxBytes) {
        return encoded;
      }
      width = (width * 0.75).round();
      height = (height * 0.75).round();
    }

    throw StateError('Unable to compress frame below $maxBytes bytes.');
  }

  img.Image _resizeWithinBounds(img.Image image, int boundW, int boundH) {
    if (image.width <= boundW && image.height <= boundH) {
      return image;
    }
    final widthRatio = boundW / image.width;
    final heightRatio = boundH / image.height;
    final scale = widthRatio < heightRatio ? widthRatio : heightRatio;
    final targetW = (image.width * scale).round().clamp(1, boundW);
    final targetH = (image.height * scale).round().clamp(1, boundH);
    return img.copyResize(image, width: targetW, height: targetH);
  }
}
