import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const maxAnnouncementImageBytes = 150000;
const maxAnnouncementSourceBytes = 5 * 1024 * 1024;

Uint8List compressAnnouncementImage(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > maxAnnouncementSourceBytes) {
    throw StateError('Choose an original image no larger than 5 MB.');
  }

  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);

  if (decoder == null || info == null) {
    throw StateError('Could not read this image. Choose JPG, PNG, or WebP.');
  }

  if (info.width <= 0 ||
      info.height <= 0 ||
      info.width * info.height > 24000000) {
    throw StateError('Choose an image no larger than 24 megapixels.');
  }

  // Smaller images stay unchanged.
  if (bytes.length <= maxAnnouncementImageBytes) {
    return bytes;
  }

  final frame = decoder.decodeFrame(0);

  if (frame == null) {
    throw StateError('Could not decode this image.');
  }

  final original = img.bakeOrientation(frame);
  final longest = math.max(original.width, original.height);

  var edge = math.min(longest, 1600);

  while (true) {
    final scale = edge / longest;

    final width = math.max(1, (original.width * scale).round());

    final height = math.max(1, (original.height * scale).round());

    final resized = img.copyResize(
      original,
      width: width,
      height: height,
      interpolation: img.Interpolation.average,
    );

    // Use a white background when converting transparent images to JPEG.
    final flattened = img.Image(width: width, height: height);

    img.fill(flattened, color: img.ColorRgb8(255, 255, 255));

    img.compositeImage(flattened, resized);

    for (final quality in [88, 78, 68, 58, 45]) {
      final encoded = img.encodeJpg(flattened, quality: quality);

      if (encoded.length <= maxAnnouncementImageBytes) {
        return encoded;
      }
    }

    if (edge <= 128) {
      break;
    }

    edge = math.max(128, (edge * 0.8).floor());
  }

  throw StateError('Could not fit this image within 150 KB. Choose another.');
}
