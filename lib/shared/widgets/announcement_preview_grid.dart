import 'package:flutter/material.dart';

import '../../features/communications/presentation/pages/announcement_details_page.dart';
import 'announcement_loader.dart';

class AnnouncementPreviewGrid extends StatelessWidget {
  const AnnouncementPreviewGrid({
    super.key,
    required this.onOpenAll,
    this.revision = 0,
  });

  final VoidCallback onOpenAll;
  final int revision;

  @override
  Widget build(BuildContext context) {
    return AnnouncementLoader(
      limit: 4,
      revision: revision,
      builder: (context, announcements) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

            final columns = constraints.maxWidth < 300 || textScale > 1.4
                ? 1
                : constraints.maxWidth >= 760
                ? 4
                : 2;

            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: announcements.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                mainAxisExtent:
                    220 + (textScale > 1 ? (textScale - 1) * 130 : 0),
              ),
              itemBuilder: (context, index) {
                final announcement = announcements[index];

                final ImageProvider image =
                    announcement.imagePath.startsWith('https://')
                    ? NetworkImage(announcement.imagePath)
                    : AssetImage(announcement.imagePath);

                return Material(
                  color: const Color(0xFF153343),
                  borderRadius: BorderRadius.circular(22),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image(
                        image: image,
                        fit: BoxFit.cover,
                        errorBuilder: (_, error, stackTrace) {
                          return const Align(
                            alignment: Alignment.topCenter,
                            child: Padding(
                              padding: EdgeInsets.only(top: 65),
                              child: Icon(
                                Icons.image_not_supported_outlined,
                                color: Colors.white54,
                                size: 30,
                              ),
                            ),
                          );
                        },
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.black.withValues(alpha: 0.08),
                              Colors.black.withValues(alpha: 0.12),
                              Colors.black.withValues(alpha: 0.88),
                            ],
                            stops: const [0, 0.35, 1],
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.34),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Text(
                                announcement.date,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              announcement.title,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                height: 1.2,
                                fontWeight: FontWeight.w700,
                                letterSpacing: -0.25,
                              ),
                            ),
                            const SizedBox(height: 9),
                            Text(
                              announcement.time,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.90),
                                fontSize: 11,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                Icon(
                                  Icons.location_on_outlined,
                                  size: 12,
                                  color: Colors.white.withValues(alpha: 0.72),
                                ),
                                const SizedBox(width: 3),
                                Expanded(
                                  child: Text(
                                    announcement.location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withValues(
                                        alpha: 0.72,
                                      ),
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      Positioned.fill(
                        child: Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () {
                              final id = announcement.id;

                              if (id == null) {
                                onOpenAll();
                                return;
                              }

                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AnnouncementDetailsPage(
                                    announcementId: id,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
