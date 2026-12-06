import 'package:supabase_flutter/supabase_flutter.dart';

class PastoralService {
  PastoralService._();
  static final _client = Supabase.instance.client;
  static Future<Map<String, dynamic>> _call(
    String function,
    Map<String, dynamic> params,
  ) async {
    final data = await _client.rpc(function, params: params);
    return Map<String, dynamic>.from(data as Map);
  }

  static Future<Map<String, dynamic>> options() =>
      _call('get_pastoral_options', {});
  static Future<Map<String, dynamic>> load({
    String search = '',
    String? branch,
    String? type,
    String? status,
    bool mine = false,
    bool overdue = false,
    int page = 0,
  }) => _call('list_pastoral_cases', {
    'p_search': search,
    'p_branch_id': branch,
    'p_type': type,
    'p_status': status,
    'p_assigned_to_me': mine,
    'p_overdue': overdue,
    'p_page': page,
  });
  static Future<Map<String, dynamic>> members({
    required String branch,
    String search = '',
    int page = 0,
  }) => _call('find_pastoral_members', {
    'p_branch_id': branch,
    'p_search': search,
    'p_page': page,
  });
  static Future<void> save(
    Map<String, dynamic> data,
    Map<String, dynamic>? existing,
  ) async {
    await _client.rpc(
      'save_pastoral_case',
      params: {
        'p_data': data,
        'p_id': existing?['id'],
        'p_expected_updated_at': existing?['updated_at'],
      },
    );
  }
}
