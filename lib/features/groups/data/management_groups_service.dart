import 'package:supabase_flutter/supabase_flutter.dart';

class ManagementGroupsService {
  ManagementGroupsService._();
  static final _client = Supabase.instance.client;
  static Future<Map<String, dynamic>> loadGroups(String search) async {
    final result = await _client.rpc(
      'get_management_groups',
      params: {'p_search': search},
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<Map<String, dynamic>> loadMembers({
    required String groupId,
    required String search,
    required int page,
    bool available = false,
  }) async {
    final result = await _client.rpc(
      'get_management_group_members',
      params: {
        'p_group_id': groupId,
        'p_search': search,
        'p_page': page,
        'p_available': available,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<void> saveGroup({
    required String name,
    required String description,
    Map<String, dynamic>? existing,
  }) async {
    await _client.rpc(
      'save_management_group',
      params: {
        'p_name': name,
        'p_description': description,
        'p_id': existing?['id'],
        'p_expected_updated_at': existing?['updated_at'],
      },
    );
  }

  static Future<void> deleteGroup(Map<String, dynamic> group) async {
    await _client.rpc(
      'delete_management_group',
      params: {
        'p_id': group['id'],
        'p_expected_updated_at': group['updated_at'],
      },
    );
  }

  static Future<void> setMembership({
    required String groupId,
    required Map<String, dynamic> member,
    required bool add,
  }) async {
    await _client.rpc(
      'set_management_group_membership',
      params: {
        'p_group_id': groupId,
        'p_member_id': member['id'],
        'p_record_source': member['record_source'],
        'p_add': add,
      },
    );
  }
}
