import 'dart:async';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../communications/presentation/pages/announcement_details_page.dart';
import '../../../events/presentation/pages/events_page.dart';
import '../../data/notification_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../shared/widgets/member_page_background.dart';

class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});

  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage>
    with WidgetsBindingObserver {
  late Future<List<Map<String, dynamic>>> _future;
  Timer? _refreshTimer;
  StreamSubscription<void>? _subscription;
  bool _pendingRealtime = false;
  bool _foreground = true;
  bool _loading = true;
  bool _opening = false;
  int _loadVersion = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _subscription = NotificationService.changes.listen((_) {
      _pendingRealtime = true;
      _refreshAutomatically();
    });
    _future = _loadNotifications();
    _startAutoRefresh();
  }

  Future<List<Map<String, dynamic>>> _loadNotifications() async {
    final version = ++_loadVersion;
    _loading = true;
    try {
      return await NotificationService.load().timeout(
        const Duration(seconds: 15),
      );
    } finally {
      if (mounted && version == _loadVersion) {
        setState(() => _loading = false);
        if (_pendingRealtime) {
          scheduleMicrotask(_refreshAutomatically);
        }
      }
    }
  }

  void _startAutoRefresh() {
    _refreshTimer?.cancel();
    if (!_foreground) return;
    _refreshTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _refreshAutomatically(),
    );
  }

  void _refreshAutomatically() {
    if (!mounted || !_foreground || _loading || _opening || _markingAll) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    _pendingRealtime = false;
    // The FutureBuilder displays load failures and the timer retries later.
    unawaited(_refresh().catchError((Object _) {}));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground) {
      _startAutoRefresh();
      _refreshAutomatically();
    } else {
      _refreshTimer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _refreshTimer?.cancel();
    _subscription?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    final request = _loadNotifications();

    setState(() {
      _future = request;
    });

    await request;
  }

  Future<void> _open(Map<String, dynamic> notification) async {
    if (_opening || _markingAll) return;
    setState(() => _opening = true);
    try {
      Widget destination;

      if (notification['source_type'] == 'service') {
        final service = await Supabase.instance.client
            .from('service_sessions')
            .select('starts_at')
            .eq('id', notification['source_id'])
            .maybeSingle();

        if (!mounted) return;

        if (service == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('This service is no longer available.'),
            ),
          );

          await _refresh();
          return;
        }

        final serviceDate = DateTime.parse(
          service['starts_at'] as String,
        ).toUtc();

        destination = EventsPage(initialDate: serviceDate);
      } else {
        destination = AnnouncementDetailsPage(
          announcementId: notification['source_id'] as String,
        );
      }

      await NotificationService.markRead(
        notification['id'] as String,
        updatedAt: notification['updated_at'] as String,
      );

      if (!mounted) return;

      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => destination));

      if (!mounted) return;
      await _refresh();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the notification. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  bool _markingAll = false;

  Future<void> _markAllRead() async {
    if (_markingAll) return;

    setState(() {
      _markingAll = true;
    });

    try {
      await NotificationService.markAllRead();

      if (!mounted) return;
      await _refresh();
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not mark notifications as read. Please try again.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _markingAll = false;
        });
      }
    }
  }

  String _date(String value) {
    final date = DateTime.parse(value).toLocal();
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '${date.day}/${date.month}/${date.year} · $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 680 ? (width - 640) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Mark all as read',
            onPressed: _markingAll || _loading || _opening
                ? null
                : _markAllRead,
            icon: _markingAll
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.done_all_rounded),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: MemberPageBackground(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _future,
          builder: (context, snapshot) {
            final updating = snapshot.connectionState != ConnectionState.done;
            if (updating && !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: TextButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Could not load notifications. Retry'),
                ),
              );
            }

            final notifications = snapshot.data ?? [];
            final unreadCount = notifications
                .where((item) => item['is_unread'] == true)
                .length;

            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  12,
                  horizontalPadding,
                  40,
                ),
                children: [
                  if (updating)
                    const Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: LinearProgressIndicator(),
                    ),
                  const Text(
                    'Your church updates',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      color: AppColors.darkText,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    unreadCount == 0
                        ? 'You’re up to date.'
                        : '$unreadCount unread '
                              '${unreadCount == 1 ? 'update' : 'updates'}.',
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (notifications.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: const Color(0xFFE4EDF2)),
                      ),
                      child: const Column(
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: Color(0xFFE8F4FA),
                            child: Icon(
                              Icons.notifications_none_rounded,
                              size: 30,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          SizedBox(height: 18),
                          Text(
                            'A little quiet here',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppColors.darkText,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Church announcements and service updates '
                            'will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.5,
                              color: AppColors.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),

                  ...notifications.map((notification) {
                    final unread = notification['is_unread'] == true;
                    final announcement =
                        notification['source_type'] == 'announcement';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: unread ? const Color(0xFFF3FAFE) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                          side: BorderSide(
                            color: unread
                                ? const Color(0xFFD4EAF5)
                                : const Color(0xFFE4EDF2),
                          ),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _loading || _opening || _markingAll
                              ? null
                              : () => _open(notification),
                          child: Padding(
                            padding: const EdgeInsets.all(18),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE7F3FA),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Icon(
                                    announcement
                                        ? Icons.campaign_outlined
                                        : Icons.event_outlined,
                                    color: AppColors.primaryBlue,
                                    size: 21,
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        announcement
                                            ? 'ANNOUNCEMENT'
                                            : 'SERVICE UPDATE',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          letterSpacing: 0.8,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.mutedText,
                                        ),
                                      ),
                                      const SizedBox(height: 5),
                                      Text(
                                        notification['title'] as String,
                                        style: TextStyle(
                                          fontSize: 15,
                                          height: 1.3,
                                          fontWeight: unread
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: AppColors.darkText,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        notification['message'] as String,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          height: 1.5,
                                          color: AppColors.mutedText,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        _date(
                                          notification['updated_at'] as String,
                                        ),
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: AppColors.mutedText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (unread) ...[
                                  const SizedBox(width: 10),
                                  const Padding(
                                    padding: EdgeInsets.only(top: 4),
                                    child: Icon(
                                      Icons.circle,
                                      size: 7,
                                      color: AppColors.primaryBlue,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
