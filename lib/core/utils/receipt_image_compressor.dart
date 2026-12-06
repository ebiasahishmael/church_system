import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

const maxReceiptImageBytes = 100000;
const maxReceiptSourceBytes = 5 * 1024 * 1024;

/// Preserves smaller files. Re-encodes larger images until they fit 100 KB.
/// Returns an actual image, never truncated or padded bytes.
Uint8List compressReceiptImage(Uint8List bytes) {
  if (bytes.isEmpty || bytes.length > maxReceiptSourceBytes) {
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
  if (bytes.length <= maxReceiptImageBytes) return bytes;

  final frame = decoder.decodeFrame(0);
  if (frame == null) throw StateError('Could not decode this image.');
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

    for (final quality in [88, 80, 72, 64]) {
      final encoded = img.encodeJpg(flattened, quality: quality);
      if (encoded.length <= maxReceiptImageBytes) return encoded;
    }
    if (edge <= math.min(longest, 1000)) break;
    edge = math.max(math.min(longest, 1000), (edge * 0.8).floor());
  }
  throw StateError(
    'Could not fit this image within 100 KB. Crop it to the receipt or choose a clearer image.',
  );
}
