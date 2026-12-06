import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/r2_media_service.dart';
import '../../../shared/models/church_announcement.dart';

class ChurchAnnouncements {
  ChurchAnnouncements._();

  static Future<List<ChurchAnnouncement>> load({int? limit}) async {
    final query = Supabase.instance.client
        .from('announcements')
        .select('*, branches(name)')
        .eq('published', true)
        .order('created_at', ascending: false);

    final List<Map<String, dynamic>> rows;
    if (limit == null) {
      rows = await query;
    } else {
      rows = await query.limit(limit);
    }

    return Future.wait(
      rows.map((row) async {
        final data = Map<String, dynamic>.from(row);
        final path = data['image_path'] as String? ?? '';
        try {
          data['image_path'] = await R2MediaService.resolveImagePath(path);
        } catch (_) {
          // One unavailable image must not hide the other announcements.
          // Image widgets can show their existing error placeholder.
          data['image_path'] = '';
        }
        return ChurchAnnouncement.fromMap(data);
      }),
    );
  }
}
