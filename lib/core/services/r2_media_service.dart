import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class R2MediaService {
  R2MediaService._();

  static const maxImageBytes = 150000;

  /// Returns a permanent database reference such as `r2:<uuid>`, not a URL.
  static Future<String> uploadAnnouncementImage({
    required Uint8List bytes,
    required String? branchId,
  }) async {
    if (bytes.isEmpty || bytes.length > maxImageBytes) {
      throw ArgumentError('The image must not exceed 150 KB.');
    }

    final response = await Supabase.instance.client.functions.invoke(
      'r2-media',
      body: {
        'action': 'upload',
        'branch_id': branchId,
        'base64': base64Encode(bytes),
      },
    );

    final data = Map<String, dynamic>.from(response.data as Map);
    final reference = data['image_path'];
    if (reference is! String || !reference.startsWith('r2:')) {
      throw StateError('The upload did not return an image reference.');
    }
    return reference;
  }

  static Future<bool> cleanupUnusedImages() async {
    try {
      final response = await Supabase.instance.client.functions.invoke(
        'r2-media',
        body: {'action': 'cleanup'},
      );

      final data = Map<String, dynamic>.from(response.data as Map);

      return data['failed'] == 0;
    } catch (_) {
      // Keep pending cleanup jobs for a later retry.
      return false;
    }
  }

  /// Call when loading an announcement, before constructing its display model.
  /// Supports new R2 references and existing Supabase, HTTPS, and asset paths.
  /// Never save the returned temporary URL back to the database.
  static Future<String> resolveImagePath(String path) async {
    final client = Supabase.instance.client;
    if (path.startsWith('r2:')) {
      final response = await client.functions.invoke(
        'r2-media',
        body: {'action': 'read', 'image_path': path},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final url = data['url'];
      if (url is! String || Uri.tryParse(url)?.scheme != 'https') {
        throw StateError('Could not load the image link.');
      }
      return url;
    }
    if (path.startsWith('storage:')) {
      return client.storage
          .from('announcement-images')
          .createSignedUrl(path.substring('storage:'.length), 3600);
    }
    return path;
  }
}
