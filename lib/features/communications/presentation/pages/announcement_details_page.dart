import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/services/r2_media_service.dart';
import '../../../../shared/models/church_announcement.dart';
import '../../../../shared/widgets/member_page_background.dart';

class AnnouncementDetailsPage extends StatefulWidget {
  const AnnouncementDetailsPage({super.key, required this.announcementId});

  final String announcementId;

  @override
  State<AnnouncementDetailsPage> createState() =>
      _AnnouncementDetailsPageState();
}

class _AnnouncementDetailsPageState extends State<AnnouncementDetailsPage> {
  late Future<ChurchAnnouncement?> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<ChurchAnnouncement?> _load() async {
    final client = Supabase.instance.client;

    final row = await client
        .from('announcements')
        .select('*, branches(name)')
        .eq('id', widget.announcementId)
        .eq('published', true)
        .maybeSingle();

    if (row == null) return null;

    final data = Map<String, dynamic>.from(row);
    final imagePath = data['image_path'] as String? ?? '';
    try {
      data['image_path'] = await R2MediaService.resolveImagePath(imagePath);
    } catch (_) {
      // Keep the announcement text accessible even if an image link fails.
      data['image_path'] = '';
    }

    return ChurchAnnouncement.fromMap(data);
  }

  Widget _detailRow(IconData icon, String value) {
    if (value.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primaryBlue),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                color: AppColors.darkText,
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 680 ? (width - 640) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Announcement'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      body: MemberPageBackground(
        child: FutureBuilder<ChurchAnnouncement?>(
          future: _future,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _future = _load();
                      });
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Could not load announcement. Retry'),
                  ),
                ),
              );
            }

            final announcement = snapshot.data;

            if (announcement == null) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text(
                    'This announcement is no longer available.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.mutedText, height: 1.5),
                  ),
                ),
              );
            }

            final ImageProvider image =
                announcement.imagePath.startsWith('https://')
                ? NetworkImage(announcement.imagePath)
                : AssetImage(announcement.imagePath);

            return ListView(
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                16,
                horizontalPadding,
                40,
              ),
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Image(
                    image: image,
                    width: double.infinity,
                    fit: BoxFit.fitWidth,
                    errorBuilder: (_, error, stackTrace) {
                      return Container(
                        height: 200,
                        color: const Color(0xFFDFF1F8),
                        child: const Icon(
                          Icons.image_not_supported_outlined,
                          size: 40,
                          color: AppColors.primaryBlue,
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 24),
                const Text(
                  'CHURCH UPDATE',
                  style: TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.4,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  announcement.title,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.6,
                    height: 1.25,
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFE4EDF2)),
                  ),
                  child: Column(
                    children: [
                      _detailRow(
                        Icons.calendar_today_outlined,
                        announcement.date,
                      ),
                      _detailRow(Icons.schedule_outlined, announcement.time),
                      _detailRow(
                        Icons.location_on_outlined,
                        announcement.location,
                      ),
                      _detailRow(Icons.church_outlined, announcement.branch),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: const Color(0xFFE4EDF2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'About this announcement',
                        style: TextStyle(
                          color: AppColors.darkText,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SelectableText(
                        announcement.message,
                        style: const TextStyle(
                          color: AppColors.darkText,
                          fontSize: 15,
                          height: 1.7,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
