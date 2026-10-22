import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class AvatarService {
  AvatarService._();

  static final _supabase = Supabase.instance.client;

  static Future<void> uploadAvatar(Uint8List bytes) async {
    final userId = _supabase.auth.currentUser!.id;

    // Each member keeps one replaceable profile image.
    final path = '$userId/avatar.jpg';

    await _supabase.storage
        .from('avatars')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );

    await _supabase
        .from('profiles')
        .update({'avatar_path': path})
        .eq('id', userId);
  }

  static Future<String?> getAvatarUrl(String? avatarPath) async {
    if (avatarPath == null || avatarPath.isEmpty) {
      return null;
    }

    return _supabase.storage.from('avatars').createSignedUrl(avatarPath, 3600);
  }
}
