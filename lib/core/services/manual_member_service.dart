import 'dart:convert';
import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';

class ManualMemberService {
  ManualMemberService._();
  static Future<Map<String, dynamic>> options() async {
    final result = await Supabase.instance.client.rpc(
      'get_member_registration_options',
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<String> uploadPhoto(Uint8List bytes, String branchId) async {
    if (bytes.isEmpty || bytes.length > 70000) {
      throw StateError('Member pictures must not exceed 70 KB.');
    }
    final response = await Supabase.instance.client.functions.invoke(
      'r2-media',
      body: {
        'action': 'upload',
        'kind': 'member',
        'branch_id': branchId,
        'base64': base64Encode(bytes),
      },
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    final path = data['image_path'];
    if (path is! String || !path.startsWith('r2:')) {
      throw StateError('Picture upload failed.');
    }
    return path;
  }

  static Future<void> save(
    String id,
    Map<String, dynamic> data,
    List<String> groups,
    String? expectedUpdatedAt,
  ) async {
    await Supabase.instance.client.rpc(
      'save_manual_member',
      params: {
        'p_id': id,
        'p_data': data,
        'p_group_ids': groups,
        'p_expected_updated_at': expectedUpdatedAt,
      },
    );
  }

  static Future<Map<String, dynamic>> previewLink(String id) async {
    final result = await Supabase.instance.client.rpc(
      'preview_manual_member_link',
      params: {'p_manual_id': id},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<void> linkAccount(
    String id,
    String profileId,
    String updatedAt,
  ) async {
    await Supabase.instance.client.rpc(
      'link_manual_member_account',
      params: {
        'p_manual_id': id,
        'p_expected_profile_id': profileId,
        'p_expected_updated_at': updatedAt,
      },
    );
  }
}
