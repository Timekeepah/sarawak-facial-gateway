import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:sfg_mobile/features/face_scan/data/face_image_processor.dart';

void main() {
  group('FaceImageProcessor', () {
    const processor = FaceImageProcessor();

    test('resizes oversized input into an upright JPEG <= 400 KB', () {
      final big = img.Image(width: 1600, height: 1200);
      img.fill(big, color: img.ColorRgb8(210, 140, 110));
      final rawPng = Uint8List.fromList(img.encodePng(big));

      final output = processor.processToUprightJpeg(rawPng);

      // JPEG magic bytes FF D8 FF.
      expect(output[0], 0xFF);
      expect(output[1], 0xD8);
      expect(output[2], 0xFF);
      expect(output.length, lessThanOrEqualTo(400 * 1024));

      final decoded = img.decodeJpg(output);
      expect(decoded, isNotNull);
      expect(decoded!.width, lessThanOrEqualTo(640));
      expect(decoded.height, lessThanOrEqualTo(480));
    });

    test('throws FormatException for non-image bytes', () {
      expect(
        () => processor.processToUprightJpeg(Uint8List.fromList([1, 2, 3, 4])),
        throwsFormatException,
      );
    });
  });
}
