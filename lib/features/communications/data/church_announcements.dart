import 'package:supabase_flutter/supabase_flutter.dart';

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
        final imagePath = data['image_path'] as String;

        if (imagePath.startsWith('storage:')) {
          final path = imagePath.substring('storage:'.length);

          data['image_path'] = await Supabase.instance.client.storage
              .from('announcement-images')
              .createSignedUrl(path, 3600);
        }

        return ChurchAnnouncement.fromMap(data);
      }),
    );
  }
}
