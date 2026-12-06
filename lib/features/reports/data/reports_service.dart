import 'package:supabase_flutter/supabase_flutter.dart';
import 'report_collector.dart';

class ReportsService {
  ReportsService._();
  static final _client = Supabase.instance.client;
  static String dateKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  static Future<Map<String, dynamic>> options() async {
    final data = await _client.rpc('get_management_report_options');
    return Map<String, dynamic>.from(data as Map);
  }

  static Future<Map<String, dynamic>> load(
    Map<String, dynamic> params, {
    int page = 0,
  }) async {
    final data = await _client.rpc(
      'list_management_report',
      params: {...params, 'p_page': page},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  static Future<CompleteReport> loadComplete(
    Map<String, dynamic> params, {
    required bool Function() cancelled,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) throw StateError('Please sign in again.');
    Future<String> scope() async {
      if (_client.auth.currentUser?.id != userId) {
        throw StateError('Your login changed. Please try again.');
      }
      final profile = await _client
          .from('profiles')
          .select('role,home_branch_id')
          .eq('id', userId)
          .single();
      if (_client.auth.currentUser?.id != userId) {
        throw StateError('Your login changed. Please try again.');
      }
      return '${profile['role']}:${profile['home_branch_id']}';
    }

    final originalScope = await scope();
    final report = await collectCompleteReport(
      (page) => load(params, page: page),
      cancelled: cancelled,
    );
    if (await scope() != originalScope || cancelled()) {
      throw StateError(
        'Your access changed or printing was cancelled. Please try again.',
      );
    }
    return report;
  }
}
