import 'package:supabase_flutter/supabase_flutter.dart';

class AssetsService {
  AssetsService._();
  static final _client = Supabase.instance.client;
  static Future<Map<String, dynamic>> _call(
    String function,
    Map<String, dynamic> params,
  ) async {
    final response = await _client.rpc(function, params: params);
    return Map<String, dynamic>.from(response as Map);
  }

  static Future<Map<String, dynamic>> options() =>
      _call('get_asset_options', {});
  static Future<Map<String, dynamic>> load({
    String search = '',
    String? branch,
    String? category,
    String? status,
    String? condition,
    int page = 0,
    bool deleted = false,
  }) => _call('list_asset_register', {
    'p_search': search,
    'p_branch_id': branch,
    'p_category': category,
    'p_status': status,
    'p_condition': condition,
    'p_page': page,
    'p_deleted': deleted,
  });
  static Future<void> deleteAsset(Map<String, dynamic> asset) async {
    await _client.rpc(
      'delete_church_asset',
      params: {
        'p_id': asset['id'],
        'p_expected_updated_at': asset['updated_at'],
      },
    );
  }

  static Future<void> restoreAsset(Map<String, dynamic> asset) async {
    await _client.rpc(
      'restore_church_asset',
      params: {
        'p_id': asset['id'],
        'p_expected_updated_at': asset['updated_at'],
      },
    );
  }

  static Future<void> save(
    Map<String, dynamic> data,
    Map<String, dynamic>? existing,
  ) async {
    await _client.rpc(
      'save_church_asset',
      params: {
        'p_data': data,
        'p_id': existing?['id'],
        'p_expected_updated_at': existing?['updated_at'],
      },
    );
  }
}
