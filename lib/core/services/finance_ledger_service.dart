import 'dart:convert';
import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

class FinanceLedgerService {
  FinanceLedgerService._();

  static String dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  static Future<Map<String, dynamic>> load({
    required DateTime start,
    required DateTime end,
    String? branchId,
    String search = '',
    String? type,
    String? category,
    bool showVoided = false,
    int page = 0,
  }) async {
    final result = await Supabase.instance.client.rpc(
      'get_finance_ledger',
      params: {
        'p_start': dateKey(start),
        'p_end': dateKey(end),
        'p_branch_id': branchId,
        'p_search': search,
        'p_type': type,
        'p_category': category,
        'p_show_voided': showVoided,
        'p_page': page,
      },
    );
    return Map<String, dynamic>.from(result as Map);
  }

  static Future<String> uploadReceipt({
    required Uint8List bytes,
    required String branchId,
    required bool isPdf,
  }) async {
    final limit = isPdf ? 2000000 : 100000;
    if (bytes.isEmpty || bytes.length > limit) {
      throw StateError(
        isPdf
            ? 'PDFs must not exceed 2 MB.'
            : 'Receipt images must not exceed 100 KB.',
      );
    }
    final response = await Supabase.instance.client.functions.invoke(
      'r2-media',
      body: {
        'action': 'upload',
        'kind': 'finance',
        'branch_id': branchId,
        'content_type': isPdf ? 'application/pdf' : 'image/jpeg',
        'base64': base64Encode(bytes),
      },
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    final path = data['image_path'];
    if (path is! String || !path.startsWith('r2:')) {
      throw StateError('The receipt upload did not return a reference.');
    }
    return path;
  }

  static Future<void> create({
    required String id,
    required String branchId,
    required DateTime date,
    required String type,
    required String category,
    required String description,
    required int amountPesewas,
    required String method,
    String? receipt,
  }) async {
    await Supabase.instance.client.rpc(
      'create_finance_entry',
      params: {
        'p_id': id,
        'p_branch_id': branchId,
        'p_date': dateKey(date),
        'p_type': type,
        'p_category': category,
        'p_description': description,
        'p_amount_pesewas': amountPesewas,
        'p_method': method,
        'p_receipt': receipt,
      },
    );
  }

  static Future<void> edit({
    required String id,
    required DateTime date,
    required String type,
    required String category,
    required String description,
    required int amountPesewas,
    required String method,
    required String expectedUpdatedAt,
    String? receipt,
  }) async {
    await Supabase.instance.client.rpc(
      'edit_finance_entry',
      params: {
        'p_id': id,
        'p_date': dateKey(date),
        'p_type': type,
        'p_category': category,
        'p_description': description,
        'p_amount_pesewas': amountPesewas,
        'p_method': method,
        'p_receipt': receipt,
        'p_expected_updated_at': expectedUpdatedAt,
      },
    );
  }

  static Future<void> restore(String id) async {
    await Supabase.instance.client.rpc(
      'restore_finance_entry',
      params: {'p_id': id},
    );
  }

  static Future<void> voidEntry(String id, String reason) async {
    await Supabase.instance.client.rpc(
      'void_finance_entry',
      params: {'p_id': id, 'p_reason': reason},
    );
  }
}
