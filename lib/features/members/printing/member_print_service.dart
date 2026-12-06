import 'package:supabase_flutter/supabase_flutter.dart';

class MemberPrintService {
  MemberPrintService._();

  static Future<List<Map<String, dynamic>>> loadAll(
    String search, {
    required void Function(String) progress,
    required bool Function() cancelled,
  }) async {
    final client = Supabase.instance.client;
    final actor = client.auth.currentUser?.id;
    if (actor == null) throw StateError('Please sign in again.');
    Future<String> scope() async {
      if (client.auth.currentUser?.id != actor) {
        throw StateError('Your login changed. Please try again.');
      }
      final row = await client
          .from('profiles')
          .select('role, home_branch_id')
          .eq('id', actor)
          .single();
      return '${row['role']}|${row['home_branch_id']}';
    }

    final originalScope = await scope();
    final members = <Map<String, dynamic>>[];
    final seen = <String>{};
    int? expected;
    var offset = 0;
    while (true) {
      if (cancelled()) return [];
      final response = await client.rpc(
        'list_church_members',
        params: {'p_search': search, 'p_offset': offset, 'p_limit': 100},
      );
      final batch = List<Map<String, dynamic>>.from(response as List);
      if (batch.isEmpty) break;
      final count = int.tryParse(batch.first['total_count'].toString());
      if (count == null || count < 0) {
        throw StateError(
          'The member count could not be checked. Please retry.',
        );
      }
      expected ??= count;
      if (count != expected) {
        throw StateError(
          'The member list changed while loading. Please try printing again.',
        );
      }
      for (final member in batch) {
        final key = '${member['record_source']}:${member['id']}';
        if (!seen.add(key)) {
          throw StateError(
            'The member list changed while loading. Please try printing again.',
          );
        }
        members.add(member);
      }
      progress('Loaded ${members.length} of $expected members…');
      offset += batch.length;
      if (offset >= expected) break;
    }
    if (cancelled()) return [];
    if (originalScope != await scope()) {
      throw StateError(
        'Your management access changed. Please reload and try again.',
      );
    }
    if (members.length != (expected ?? 0)) {
      throw StateError(
        'The member list changed while loading. Please try printing again.',
      );
    }
    return members;
  }
}
