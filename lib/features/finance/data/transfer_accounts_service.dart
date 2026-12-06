import 'package:supabase_flutter/supabase_flutter.dart';

class TransferAccountsService {
  TransferAccountsService._();
  static final _client = Supabase.instance.client;
  static Future<Map<String, dynamic>> load({
    String search = '',
    String? branch,
    bool? enabled,
    int page = 0,
  }) async {
    final response = await _client.rpc(
      'list_management_transfer_accounts',
      params: {
        'p_search': search,
        'p_branch_id': branch,
        'p_enabled': enabled,
        'p_page': page,
      },
    );
    return Map<String, dynamic>.from(response as Map);
  }

  static Future<void> save(
    Map<String, dynamic> data,
    Map<String, dynamic>? existing,
  ) async {
    await _client.rpc(
      'save_management_transfer_account',
      params: {
        'p_data': data,
        'p_id': existing?['id'],
        'p_expected_updated_at': existing?['updated_at'],
      },
    );
  }
}
