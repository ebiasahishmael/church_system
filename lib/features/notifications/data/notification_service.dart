import 'dart:async';
import 'package:supabase_flutter/supabase_flutter.dart';

class NotificationService {
  NotificationService._();

  static final _client = Supabase.instance.client;

  static RealtimeChannel? _channel;
  static Timer? _debounce;
  static final _changes = StreamController<void>.broadcast(
    onListen: _startWatching,
    onCancel: _stopWatching,
  );
  static Stream<void> get changes => _changes.stream;

  static void _notify() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (_changes.hasListener) {
        _changes.add(null);
      }
    });
  }

  static void _startWatching() {
    final id = _client.auth.currentUser?.id;
    if (id == null) return;
    final channel = _client.channel(
      'member-notifications-$id-${DateTime.now().microsecondsSinceEpoch}',
    );
    _channel = channel;
    channel
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notifications',
          callback: (_) {
            if (_client.auth.currentUser?.id == id) {
              _notify();
            }
          },
        )
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'notification_reads',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'member_id',
            value: id,
          ),
          callback: (_) {
            if (_client.auth.currentUser?.id == id) {
              _notify();
            }
          },
        )
        .subscribe((status, error) {
          if (status == RealtimeSubscribeStatus.subscribed &&
              _client.auth.currentUser?.id == id) {
            _notify();
          }
        });
  }

  static void _stopWatching() {
    _debounce?.cancel();
    final channel = _channel;
    _channel = null;
    if (channel != null) {
      unawaited(
        _client
            .removeChannel(channel)
            .then<void>((_) {})
            .catchError((Object _) {}),
      );
    }
  }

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

    if (_client.auth.currentUser?.id != user.id) return [];

    return notifications.map((row) {
      final readAt = readTimes[row['id']];
      final updatedAt = DateTime.parse(row['updated_at'] as String);

      return <String, dynamic>{
        ...row,
        'is_unread': readAt == null || readAt.isBefore(updatedAt),
      };
    }).toList();
  }

  static Future<void> markRead(
    String notificationId, {
    required String updatedAt,
  }) async {
    final user = _client.auth.currentUser;
    if (user == null) {
      throw StateError('Please sign in again.');
    }
    await _client.from('notification_reads').upsert({
      'notification_id': notificationId,
      'member_id': user.id,
      'read_at': updatedAt,
    }, onConflict: 'notification_id,member_id');
    _notify();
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
    _notify();
  }
}
