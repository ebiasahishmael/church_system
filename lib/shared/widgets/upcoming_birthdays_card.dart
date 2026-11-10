import 'dart:async';

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';

class UpcomingBirthdaysCard extends StatefulWidget {
  const UpcomingBirthdaysCard({super.key});

  @override
  State<UpcomingBirthdaysCard> createState() => _UpcomingBirthdaysCardState();
}

class _UpcomingBirthdaysCardState extends State<UpcomingBirthdaysCard>
    with WidgetsBindingObserver {
  List<Map<String, dynamic>> _birthdays = [];

  Timer? _pollTimer;
  Timer? _midnightTimer;

  bool _loading = true;
  bool _fetching = false;
  bool _hasError = false;
  bool _active = true;
  final _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _active =
        WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

    _load();

    if (_active) {
      _startTimers();
    }
  }

  void _startTimers() {
    _pollTimer?.cancel();
    _midnightTimer?.cancel();

    _pollTimer = Timer.periodic(const Duration(minutes: 1), (_) => _load());

    final now = DateTime.now().toUtc();
    final midnight = DateTime.utc(now.year, now.month, now.day + 1);

    _midnightTimer = Timer(
      midnight.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted || !_active) return;

        _load();
        _startTimers();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _active = state == AppLifecycleState.resumed;

    if (_active) {
      _load();
      _startTimers();
    } else {
      _pollTimer?.cancel();
      _midnightTimer?.cancel();
    }
  }

  Future<void> _load() async {
    if (_fetching || !mounted || !_active) return;

    _fetching = true;

    try {
      final client = Supabase.instance.client;
      final response = await client.rpc('get_upcoming_birthdays');

      final rows = List<Map<String, dynamic>>.from(response as List);

      final birthdays = await Future.wait(
        rows.map((row) async {
          final item = Map<String, dynamic>.from(row);
          final path = item['avatar_path'] as String?;

          item['avatar_url'] = null;

          if (path != null && path.trim().isNotEmpty) {
            try {
              item['avatar_url'] = await client.storage
                  .from('avatars')
                  .createSignedUrl(path, 3600);
            } catch (_) {
              // Initials remain available if the photo fails.
            }
          }

          return item;
        }),
      );

      if (!mounted) return;

      setState(() {
        _birthdays = birthdays;
        _hasError = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _hasError = true;
        _loading = false;
      });
    } finally {
      _fetching = false;
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _scrollController.dispose();
    super.dispose();
  }

  String _initials(String name) {
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .where((word) => word.isNotEmpty)
        .take(2)
        .map((word) => word.substring(0, 1).toUpperCase())
        .join();
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');

    if (date == null) return 'Date unavailable';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]}';
  }

  Widget _birthdayRow(Map<String, dynamic> birthday) {
    final rawName = birthday['full_name']?.toString().trim() ?? '';
    final name = rawName.isEmpty ? 'Church member' : rawName;

    final branch = birthday['branch_name'] as String? ?? 'Branch not selected';

    final avatarUrl = birthday['avatar_url'] as String?;

    final days = int.tryParse(birthday['days_until'].toString()) ?? 0;

    final timing = days == 0
        ? 'Today!'
        : days == 1
        ? 'Tomorrow'
        : 'In $days days';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: const Color(0xFFFFF3DC),
            foregroundImage: avatarUrl == null ? null : NetworkImage(avatarUrl),
            onForegroundImageError: avatarUrl == null
                ? null
                : (error, stackTrace) {},
            child: Text(
              _initials(name),
              style: const TextStyle(
                color: Color(0xFFA47520),
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  branch,
                  style: const TextStyle(
                    color: AppColors.mutedText,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  '${_date(birthday['birthday_date'])} · $timing',
                  style: TextStyle(
                    color: days == 0
                        ? const Color(0xFF25856A)
                        : const Color(0xFFA47520),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          if (days == 0)
            const Padding(
              padding: EdgeInsets.only(left: 8),
              child: Icon(
                Icons.celebration_outlined,
                color: Color(0xFFB78020),
                size: 21,
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 300,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.cake_outlined, color: Color(0xFFB78020), size: 23),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Upcoming birthdays',
                  style: TextStyle(
                    color: AppColors.darkText,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text(
            'Next 30 days · Updates automatically',
            style: TextStyle(
              color: AppColors.mutedText,
              fontSize: 11,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: ListView(
                      controller: _scrollController,
                      primary: false,
                      padding: const EdgeInsets.only(right: 12),
                      children: [
                        if (_hasError)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: Text(
                              'Could not update birthdays. Retrying automatically.',
                              style: TextStyle(
                                color: AppColors.mutedText,
                                fontSize: 12,
                                height: 1.5,
                              ),
                            ),
                          ),
                        if (_birthdays.isEmpty && !_hasError)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 24),
                            child: Text(
                              'No birthdays in the next 30 days.',
                              style: TextStyle(
                                color: AppColors.mutedText,
                                fontSize: 13,
                                height: 1.5,
                              ),
                            ),
                          ),
                        for (final birthday in _birthdays)
                          _birthdayRow(birthday),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
