import 'package:supabase_flutter/supabase_flutter.dart';

class GivingService {
  GivingService._();

  static final _client = Supabase.instance.client;

  static Future<Map<String, dynamic>> initialize({
    required String requestId,
    required int amountPesewas,
    required String category,
  }) async {
    final response = await _client.functions.invoke(
      'initialize-giving',
      body: {
        'request_id': requestId,
        'amount_pesewas': amountPesewas,
        'category': category,
      },
    );

    final data = Map<String, dynamic>.from(response.data as Map);

    if (response.status != 200 || data['authorization_url'] == null) {
      throw StateError(data['error'] as String? ?? 'Could not start checkout.');
    }

    return data;
  }

  static Future<String> verify(String reference) async {
    final response = await _client.functions.invoke(
      'verify-giving',
      body: {'reference': reference},
    );

    final data = Map<String, dynamic>.from(response.data as Map);

    if (response.status != 200 || data['status'] == null) {
      throw StateError(
        data['error'] as String? ?? 'Could not verify the payment.',
      );
    }

    return data['status'] as String;
  }

  static Future<List<Map<String, dynamic>>> loadTransferAccounts() async {
    final userId = _client.auth.currentUser!.id;

    final profile = await _client
        .from('profiles')
        .select('home_branch_id')
        .eq('id', userId)
        .single();

    final branchId = profile['home_branch_id'] as String?;

    if (branchId == null) return [];

    final rows = await _client
        .from('giving_payment_accounts')
        .select()
        .eq('branch_id', branchId)
        .eq('enabled', true)
        .order('provider_name');

    return List<Map<String, dynamic>>.from(rows);
  }

  static Future<List<Map<String, dynamic>>> loadHistory() async {
    final rows = await _client
        .from('giving_transactions')
        .select()
        .eq('member_id', _client.auth.currentUser!.id)
        .order('created_at', ascending: false)
        .limit(15);

    return List<Map<String, dynamic>>.from(rows);
  }
}
