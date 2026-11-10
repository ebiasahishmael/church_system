import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/announcement_loader.dart';
import '../../../../shared/widgets/member_page_background.dart';
import 'announcement_details_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../shared/widgets/member_search.dart';

class AnnouncementsPage extends StatelessWidget {
  const AnnouncementsPage({super.key});

  Future<void> _openSearch(BuildContext context) async {
    await showMemberSearch(
      context,
      hint: 'Search announcements',
      loadItems: () async {
        final rows = await Supabase.instance.client
            .from('announcements')
            .select('id, title, message, location, starts_at, branches(name)')
            .eq('published', true)
            .order('starts_at', ascending: false);

        return rows.map((row) {
          final id = row['id'] as String;
          final title = row['title'] as String? ?? 'Announcement';
          final location = row['location'] as String? ?? '';
          final message = row['message'] as String? ?? '';
          final date = DateTime.tryParse(row['starts_at'] as String? ?? '');
          final branch = row['branches'];
          final branchName = branch is Map
              ? branch['name'] as String? ?? ''
              : 'All branches';

          return MemberSearchItem(
            title: title,
            subtitle: [
              if (date != null) date.toUtc().toIso8601String().substring(0, 10),
              if (location.isNotEmpty) location,
              if (branchName.isNotEmpty) branchName,
            ].join(' · '),
            keywords: '$message ${date == null ? '' : memberSearchDate(date)}',
            onSelected: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => AnnouncementDetailsPage(announcementId: id),
                ),
              );
            },
          );
        }).toList();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 680 ? (width - 640) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Announcements'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Search announcements',
            onPressed: () => _openSearch(context),
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: MemberPageBackground(
        child: AnnouncementLoader(
          builder: (context, announcements) {
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                16,
                horizontalPadding,
                40,
              ),
              children: [
                const Text(
                  'Stay connected with the latest news and announcements.',
                  style: TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 14,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 24),
                if (announcements.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(28),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE4EDF2)),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.campaign_outlined,
                          color: AppColors.primaryBlue,
                          size: 36,
                        ),
                        SizedBox(height: 14),
                        Text(
                          'No announcements yet',
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'New updates from your church will appear here.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppColors.mutedText,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                for (final announcement in announcements) ...[
                  Material(
                    color: Colors.white,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                      side: const BorderSide(color: Color(0xFFE4EDF2)),
                    ),
                    child: InkWell(
                      onTap: announcement.id == null
                          ? null
                          : () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AnnouncementDetailsPage(
                                    announcementId: announcement.id!,
                                  ),
                                ),
                              );
                            },
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(14),
                              child: Image(
                                image:
                                    announcement.imagePath.startsWith(
                                      'https://',
                                    )
                                    ? NetworkImage(announcement.imagePath)
                                    : AssetImage(announcement.imagePath)
                                          as ImageProvider,
                                width: 84,
                                height: 100,
                                fit: BoxFit.cover,
                                errorBuilder: (_, error, stackTrace) {
                                  return Container(
                                    width: 84,
                                    height: 100,
                                    color: const Color(0xFFEAF6FB),
                                    child: const Icon(
                                      Icons.image_outlined,
                                      color: AppColors.primaryBlue,
                                    ),
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    announcement.title,
                                    maxLines: 3,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.darkText,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 1.3,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    announcement.date,
                                    style: const TextStyle(
                                      color: AppColors.primaryBlue,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    announcement.time,
                                    style: const TextStyle(
                                      color: AppColors.mutedText,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 5),
                                  Text(
                                    announcement.location,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppColors.mutedText,
                                      fontSize: 12,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Padding(
                              padding: EdgeInsets.only(top: 3),
                              child: Icon(
                                Icons.chevron_right,
                                color: AppColors.mutedText,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
