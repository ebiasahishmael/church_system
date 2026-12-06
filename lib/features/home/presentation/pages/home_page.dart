import 'package:flutter/material.dart';
import '../../../../shared/widgets/teaching_carousel.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/daily_verse_card.dart';
import '../../../teachings/presentation/pages/teachings_page.dart';
import '../../../communications/presentation/pages/announcements_page.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../profile/data/profile_completion_service.dart';
import '../../../../core/services/avatar_service.dart';

import '../../../../shared/widgets/announcement_preview_grid.dart';
import '../../../../shared/widgets/upcoming_events_preview.dart';
import '../../../../shared/widgets/notification_bell.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.onOpenEvents,
    required this.onOpenProfile,
    this.profileRevision = 0,
  });

  final VoidCallback onOpenEvents;
  final VoidCallback onOpenProfile;
  final int profileRevision;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  Map<String, dynamic>? _profile;
  String? _avatarUrl;
  String? _profileError;

  int _contentRevision = 0;

  Future<void> _refreshHome() async {
    setState(() {
      _contentRevision++;
    });

    await _loadMember();
  }

  @override
  void initState() {
    super.initState();
    _loadMember();
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.profileRevision != widget.profileRevision) {
      _loadMember();
    }
  }

  Future<void> _loadMember() async {
    try {
      final profile = await ProfileCompletionService.loadMyProfile();

      final branchId = profile['home_branch_id'] as String?;
      String branchName = 'Branch not selected';

      if (branchId != null) {
        final branch = await Supabase.instance.client
            .from('branches')
            .select('name')
            .eq('id', branchId)
            .maybeSingle();

        branchName = branch?['name'] as String? ?? branchName;
      }

      final avatarUrl = await AvatarService.getAvatarUrl(
        profile['avatar_path'] as String?,
      );

      if (!mounted) return;

      setState(() {
        _profile = {...profile, 'branch_name': branchName};
        _avatarUrl = avatarUrl;
        _profileError = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _profileError = 'Could not refresh your profile.';
      });
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));

    if (parts.isEmpty || parts.first.isEmpty) return '?';

    return parts
        .take(2)
        .map((part) => part.substring(0, 1).toUpperCase())
        .join();
  }

  String get _greeting {
    final hour = DateTime.now().hour;

    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final savedName = (_profile?['full_name'] as String? ?? '').trim();
    final fullName = savedName.isEmpty ? 'Church Member' : savedName;
    final firstName = fullName.split(RegExp(r'\s+')).first;

    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth > 880
        ? (screenWidth - 840) / 2
        : 20.0;

    void openAnnouncements() {
      Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const AnnouncementsPage()));
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 72,
        titleSpacing: horizontalPadding,
        title: Row(
          children: [
            Image.asset(
              'assets/images/Miracle-Manna-Icon.png',
              width: 32,
              height: 36,
              fit: BoxFit.contain,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Miracle Manna',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: AppColors.darkText,
                ),
              ),
            ),
          ],
        ),
        actions: [
          const NotificationBell(),
          const SizedBox(width: 4),
          Padding(
            padding: const EdgeInsets.only(right: 20),
            child: Semantics(
              button: true,
              label: 'Open my profile',
              child: Tooltip(
                message: 'My profile',
                child: Material(
                  color: Colors.white,
                  shape: const CircleBorder(),
                  child: InkWell(
                    onTap: widget.onOpenProfile,
                    customBorder: const CircleBorder(),
                    child: Padding(
                      padding: const EdgeInsets.all(3),
                      child: CircleAvatar(
                        radius: 19,
                        backgroundColor: const Color(0xFFE1F2F9),
                        foregroundImage: _avatarUrl == null
                            ? null
                            : NetworkImage(_avatarUrl!),
                        child: Text(
                          _initials(fullName),
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEAF6FB), Color(0xFFF5F9FC), Color(0xFFFFFFFF)],
            stops: [0.0, 0.45, 1.0],
          ),
        ),
        child: RefreshIndicator(
          color: AppColors.primaryBlue,
          onRefresh: _refreshHome,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              12,
              horizontalPadding,
              100,
            ),
            children: [
              Text(
                _profile == null ? 'Welcome to your church home' : _greeting,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: AppColors.mutedText,
                ),
              ),
              const SizedBox(height: 4),
              LayoutBuilder(
                builder: (context, constraints) {
                  final name = Text(
                    _profile == null ? 'Welcome' : '$firstName.',
                    style: const TextStyle(
                      fontSize: 30,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                      color: AppColors.darkText,
                    ),
                  );

                  final branchBadge = Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE7F3F8),
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      _profile?['branch_name'] as String? ??
                          'Loading branch...',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.primaryBlue,
                      ),
                    ),
                  );

                  final largeText =
                      MediaQuery.textScalerOf(context).scale(30) > 36;

                  if (constraints.maxWidth < 340 || largeText) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        name,
                        const SizedBox(height: 10),
                        Align(
                          alignment: Alignment.centerRight,
                          child: branchBadge,
                        ),
                      ],
                    );
                  }

                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: name),
                      const SizedBox(width: 12),
                      Flexible(
                        child: Align(
                          alignment: Alignment.centerRight,
                          child: branchBadge,
                        ),
                      ),
                    ],
                  );
                },
              ),
              if (_profileError != null)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _loadMember,
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('Refresh your profile'),
                  ),
                ),
              const SizedBox(height: 24),

              const DailyVerseCard(),

              const SizedBox(height: 30),
              _SectionHeader(
                title: 'Sermons & Teachings',
                actionLabel: 'See all',
                onActionPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const TeachingsPage()),
                  );
                },
              ),
              const SizedBox(height: 14),
              const TeachingCarousel(),

              const SizedBox(height: 30),
              _SectionHeader(
                title: 'Announcements',
                actionLabel: 'View all',
                onActionPressed: openAnnouncements,
              ),
              const SizedBox(height: 14),
              AnnouncementPreviewGrid(
                revision: widget.profileRevision + _contentRevision,
                onOpenAll: openAnnouncements,
              ),

              const SizedBox(height: 30),
              _SectionHeader(
                title: 'Upcoming events',
                actionLabel: 'Calendar',
                onActionPressed: widget.onOpenEvents,
              ),
              const SizedBox(height: 14),
              UpcomingEventsPreview(
                revision: widget.profileRevision + _contentRevision,
                onOpenCalendar: widget.onOpenEvents,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// class _CheckInCard extends StatelessWidget {
//   const _CheckInCard({required this.onCheckIn});

//   final VoidCallback onCheckIn;

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.all(20),
//       decoration: BoxDecoration(
//         color: AppColors.primaryBlue,
//         borderRadius: BorderRadius.circular(24),
//       ),
//       child: Column(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const Icon(Icons.qr_code_scanner, color: Colors.white, size: 34),
//           const SizedBox(height: 18),
//           const Text(
//             'Attending a service?',
//             style: TextStyle(
//               color: Colors.white,
//               fontSize: 21,
//               fontWeight: FontWeight.bold,
//             ),
//           ),
//           const SizedBox(height: 6),
//           const Text(
//             'Scan the branch QR code to record your attendance.',
//             style: TextStyle(color: Color(0xFFD9F2FC)),
//           ),
//           const SizedBox(height: 18),
//           FilledButton.icon(
//             onPressed: onCheckIn,
//             icon: const Icon(Icons.qr_code_scanner),
//             label: const Text('Check in now'),
//             style: FilledButton.styleFrom(
//               backgroundColor: Colors.white,
//               foregroundColor: AppColors.primaryBlue,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.actionLabel,
    required this.onActionPressed,
  });

  final String title;
  final String actionLabel;
  final VoidCallback onActionPressed;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 18,
              height: 1.3,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.35,
              color: AppColors.darkText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        TextButton(
          onPressed: onActionPressed,
          style: TextButton.styleFrom(
            foregroundColor: AppColors.primaryBlue,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(48, 48),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 3),
              const Icon(Icons.arrow_forward_rounded, size: 15),
            ],
          ),
        ),
      ],
    );
  }
}

// class _AnnouncementCard extends StatelessWidget {
//   const _AnnouncementCard({
//     required this.icon,
//     required this.title,
//     required this.message,
//     required this.color,
//   });

//   final IconData icon;
//   final String title;
//   final String message;
//   final Color color;

//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       margin: const EdgeInsets.only(bottom: 12),
//       child: ListTile(
//         contentPadding: const EdgeInsets.all(16),
//         leading: CircleAvatar(
//           backgroundColor: color.withValues(alpha: 0.14),
//           child: Icon(icon, color: color),
//         ),
//         title: Text(title),
//         subtitle: Text(message),
//       ),
//     );
//   }
// }

// class _EventPreviewCard extends StatelessWidget {
//   const _EventPreviewCard({
//     required this.day,
//     required this.month,
//     required this.title,
//     required this.time,
//     required this.location,
//     required this.onTap,
//   });

//   final String day;
//   final String month;
//   final String title;
//   final String time;
//   final String location;
//   final VoidCallback onTap;

//   @override
//   Widget build(BuildContext context) {
//     return Card(
//       margin: const EdgeInsets.only(bottom: 12),
//       child: ListTile(
//         contentPadding: const EdgeInsets.all(16),
//         leading: SizedBox(
//           width: 48,
//           height: 48,
//           child: DecoratedBox(
//             decoration: BoxDecoration(
//               color: const Color(0xFFE4F4FB),
//               borderRadius: BorderRadius.circular(12),
//             ),
//             child: Center(
//               child: Column(
//                 mainAxisSize: MainAxisSize.min,
//                 children: [
//                   Text(
//                     day,
//                     style: const TextStyle(
//                       fontSize: 17,
//                       fontWeight: FontWeight.bold,
//                       color: AppColors.primaryBlue,
//                     ),
//                   ),
//                   Text(
//                     month,
//                     style: const TextStyle(
//                       fontSize: 10,
//                       fontWeight: FontWeight.bold,
//                       color: AppColors.primaryBlue,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ),
//         title: Text(title),
//         subtitle: Text('$time • $location'),
//         trailing: const Icon(Icons.chevron_right),
//         onTap: () => onTap(),
//       ),
//     );
//   }
// }
