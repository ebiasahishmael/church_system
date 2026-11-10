import 'dart:typed_data';

import 'package:image/image.dart' as img;

const maxAnnouncementImageBytes = 10000;

Uint8List compressAnnouncementImage(Uint8List sourceBytes) {
  final decoded = img.decodeImage(sourceBytes);

  if (decoded == null) {
    throw StateError('Could not read this image. Choose a JPG or PNG.');
  }

  final source = img.bakeOrientation(decoded);
  final longestSide = source.width > source.height
      ? source.width
      : source.height;

  for (final targetSize in [640, 512, 400, 320, 256, 192, 128, 96, 64]) {
    final size = longestSide < targetSize ? longestSide : targetSize;

    final resized = source.width >= source.height
        ? img.copyResize(
            source,
            width: size,
            interpolation: img.Interpolation.average,
          )
        : img.copyResize(
            source,
            height: size,
            interpolation: img.Interpolation.average,
          );

    for (final quality in [80, 65, 50, 35, 20]) {
      final encoded = img.encodeJpg(resized, quality: quality);

      if (encoded.length <= maxAnnouncementImageBytes) {
        return Uint8List.fromList(encoded);
      }
    }
  }

  throw StateError(
    'Could not reduce this image below 10 KB. Please choose another image.',
  );
}
