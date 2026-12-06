import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const maxTransferFlyerBytes = 150000;

Uint8List compressTransferFlyer(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > 5 * 1024 * 1024) {
    throw StateError('Choose an original image no larger than 5 MB.');
  }

  final decoder = img.findDecoderForData(bytes);
  final info = decoder?.startDecode(bytes);

  if (decoder == null || info == null) {
    throw StateError('Could not read this image.');
  }

  if (info.width <= 0 ||
      info.height <= 0 ||
      info.width * info.height > 24000000) {
    throw StateError('Choose an image below 24 megapixels.');
  }

  final isJpeg =
      bytes.length >= 3 &&
      bytes[0] == 0xff &&
      bytes[1] == 0xd8 &&
      bytes[2] == 0xff;

  if (isJpeg && bytes.length <= maxTransferFlyerBytes) {
    return bytes;
  }

  final frame = decoder.decodeFrame(0);

  if (frame == null) {
    throw StateError('Could not decode this image.');
  }

  final original = img.bakeOrientation(frame);
  final longest = math.max(original.width, original.height);

  var edge = math.min(longest, 2000);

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

    final flattened = img.Image(width: width, height: height);

    img.fill(flattened, color: img.ColorRgb8(255, 255, 255));

    img.compositeImage(flattened, resized);

    for (final quality in [88, 78, 68, 58, 45]) {
      final encoded = img.encodeJpg(flattened, quality: quality);

      if (encoded.length <= maxTransferFlyerBytes) {
        return encoded;
      }
    }

    if (edge <= 128) {
      break;
    }

    edge = math.max(128, (edge * 0.8).floor());
  }

  throw StateError('Could not reduce this image to 150 KB.');
}
