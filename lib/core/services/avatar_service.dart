import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:miracle_manna/core/utils/avatar_image_compressor.dart';
import 'package:miracle_manna/core/services/r2_media_service.dart';

class AvatarService {
  AvatarService._();

  static final _supabase = Supabase.instance.client;

  static Future<void> uploadAvatar(Uint8List bytes) async {
    if (_supabase.auth.currentUser == null) {
      throw StateError('Please sign in again.');
    }

    final compressedBytes = await compute(compressAvatarImage, bytes);

    if (compressedBytes.isEmpty ||
        compressedBytes.length > maxAvatarImageBytes) {
      throw StateError('The profile picture must not exceed 70 KB.');
    }

    // Upload the image to R2.
    final uploadResponse = await _supabase.functions.invoke(
      'r2-media',
      body: {
        'action': 'upload',
        'kind': 'avatar',
        'base64': base64Encode(compressedBytes),
      },
    );

    final uploaded = Map<String, dynamic>.from(uploadResponse.data as Map);

    final imagePath = uploaded['image_path'];

    if (imagePath is! String || !imagePath.startsWith('r2:')) {
      throw StateError('Could not upload your profile picture.');
    }

    // Save the R2 reference to the signed-in user's profile.
    final saveResponse = await _supabase.functions.invoke(
      'r2-media',
      body: {'action': 'set-avatar', 'image_path': imagePath},
    );

    final saved = Map<String, dynamic>.from(saveResponse.data as Map);

    if (saved['saved'] != true) {
      throw StateError('Could not update your profile picture.');
    }

    await R2MediaService.cleanupUnusedImages();
  }

  static Future<String?> getAvatarUrl(String? avatarPath) async {
    if (avatarPath == null || avatarPath.trim().isEmpty) {
      return null;
    }

    try {
      if (avatarPath.startsWith('r2:')) {
        return await R2MediaService.resolveImagePath(avatarPath);
      }

      if (avatarPath.startsWith('https://')) {
        return avatarPath;
      }

      // Continue supporting existing Supabase profile pictures.
      return await _supabase.storage
          .from('avatars')
          .createSignedUrl(avatarPath, 3600);
    } catch (_) {
      return null;
    }
  }
}
