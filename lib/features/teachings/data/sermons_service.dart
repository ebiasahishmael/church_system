import 'dart:convert';
import 'dart:typed_data';
import '../../../core/services/r2_media_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class SermonsService {
  static bool validFacebook(String value) {
    final uri = Uri.tryParse(value.trim());
    if (uri == null ||
        uri.scheme != 'https' ||
        uri.userInfo.isNotEmpty ||
        uri.path.length < 2) {
      return false;
    }
    return uri.host == 'facebook.com' ||
        uri.host.endsWith('.facebook.com') ||
        uri.host == 'fb.watch' ||
        uri.host.endsWith('.fb.watch');
  }

  static Future<Map<String, dynamic>> load({
    bool management = false,
    String search = '',
    int offset = 0,
    int limit = 25,
  }) async {
    final response = await Supabase.instance.client.rpc(
      'list_sermons',
      params: {
        'p_management': management,
        'p_search': search,
        'p_offset': offset,
        'p_limit': limit,
      },
    );
    final data = Map<String, dynamic>.from(response as Map);
    data['rows'] = await Future.wait(
      List<Map<String, dynamic>>.from(data['rows'] as List).map((row) async {
        final path = row['thumbnail_url'] as String? ?? '';
        try {
          row['thumbnail_display_url'] = path.isEmpty
              ? ''
              : await R2MediaService.resolveImagePath(path);
        } catch (_) {
          row['thumbnail_display_url'] = '';
        }
        return row;
      }),
    );
    return data;
  }

  static Future<String> uploadThumbnail(
    Uint8List bytes,
    String? branchId,
  ) async {
    if (bytes.isEmpty || bytes.length > 100000) {
      throw StateError('The thumbnail must not exceed 100 KB.');
    }
    final response = await Supabase.instance.client.functions.invoke(
      'r2-media',
      body: {
        'action': 'upload',
        'kind': 'sermon',
        'branch_id': branchId,
        'base64': base64Encode(bytes),
      },
    );
    final reference = (response.data as Map)['image_path'];
    if (reference is! String || !reference.startsWith('r2:')) {
      throw StateError('The upload did not return an image reference.');
    }
    return reference;
  }

  static Future<void> save(Map<String, dynamic> values, String? id) async {
    await Supabase.instance.client.rpc(
      'save_sermon',
      params: {'p_values': values, 'p_id': id},
    );
  }

  static Future<void> delete(String id) async {
    await Supabase.instance.client.rpc('delete_sermon', params: {'p_id': id});
  }
}
