import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  NotificationService._();

  static final _client = Supabase.instance.client;

  static Future<List<Map<String, dynamic>>> load() async {
    final user = _client.auth.currentUser;

    if (user == null) return [];

    final notifications = await _client
        .from('notifications')
        .select()
        .order('updated_at', ascending: false);

    final reads = await _client
        .from('notification_reads')
        .select('notification_id, read_at')
        .eq('member_id', user.id);

    final readTimes = <String, DateTime>{
      for (final row in reads)
        row['notification_id'] as String: DateTime.parse(
          row['read_at'] as String,
        ),
    };

    return notifications.map((row) {
      final readAt = readTimes[row['id']];
      final updatedAt = DateTime.parse(row['updated_at'] as String);

      return <String, dynamic>{
        ...row,
        'is_unread': readAt == null || readAt.isBefore(updatedAt),
      };
    }).toList();
  }

  static Future<void> markRead(String notificationId) async {
    await _client.from('notification_reads').upsert({
      'notification_id': notificationId,
      'member_id': _client.auth.currentUser!.id,
      'read_at': DateTime.now().toUtc().toIso8601String(),
    }, onConflict: 'notification_id,member_id');
  }

  static Future<void> markAllRead() async {
    final user = _client.auth.currentUser;
    if (user == null) return;

    final notifications = await load();

    final unread = notifications
        .where((item) => item['is_unread'] == true)
        .toList();

    if (unread.isEmpty) return;

    await _client
        .from('notification_reads')
        .upsert(
          unread.map((item) {
            return {
              'notification_id': item['id'],
              'member_id': user.id,
              'read_at': item['updated_at'],
            };
          }).toList(),
          onConflict: 'notification_id,member_id',
        );
  }
}
