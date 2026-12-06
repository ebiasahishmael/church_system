import 'package:supabase_flutter/supabase_flutter.dart';
import 'finance_print_loader.dart';

Future<List<Map<String, dynamic>>> loadFinancePrintRows({
  required String function,
  required Map<String, dynamic> params,
  required bool Function() cancelled,
}) async {
  final client = Supabase.instance.client;
  final userId = client.auth.currentUser?.id;
  if (userId == null) throw StateError('Please sign in again.');
  Future<String> scope() async {
    if (client.auth.currentUser?.id != userId) {
      throw StateError('Your login changed. Please try again.');
    }
    final profile = await client
        .from('profiles')
        .select('role, home_branch_id')
        .eq('id', userId)
        .single();
    return '${profile['role']}:${profile['home_branch_id']}';
  }

  final initialScope = await scope();
  final rows = await collectFinancePrintRows((page) async {
    final response = await client.rpc(
      function,
      params: {...params, 'p_page': page},
    );
    return Map<String, dynamic>.from(response as Map);
  }, cancelled: cancelled);
  if (cancelled() || await scope() != initialScope) {
    throw StateError(
      'Your access changed or printing was cancelled. Please try again.',
    );
  }
  return rows;
}
