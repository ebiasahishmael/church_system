import 'dart:async';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/member_page_background.dart';
import '../../../../shared/widgets/member_search.dart';

class AttendanceHistoryPage extends StatefulWidget {
  const AttendanceHistoryPage({super.key});

  @override
  State<AttendanceHistoryPage> createState() => _AttendanceHistoryPageState();
}

class _AttendanceHistoryPageState extends State<AttendanceHistoryPage>
    with WidgetsBindingObserver {
  late Future<List<Map<String, dynamic>>> _historyFuture;
  Timer? _refreshTimer;
  bool _foreground = true;
  bool _loading = true;
  bool _searchOpen = false;
  int _loadVersion = 0;

  static const _months = [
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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _historyFuture = _loadTracked();
    _startAutoRefresh();
  }

  Future<List<Map<String, dynamic>>> _loadTracked() async {
    final version = ++_loadVersion;
    _loading = true;
    try {
      return await _loadHistory().timeout(const Duration(seconds: 15));
    } finally {
      if (mounted && version == _loadVersion) setState(() => _loading = false);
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
    if (!mounted || !_foreground || _loading || _searchOpen) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    unawaited(_refresh());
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
    super.dispose();
  }

  Future<List<Map<String, dynamic>>> _loadHistory() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in to view your attendance.');
    }

    final records = await client
        .from('attendance_records')
        .select('''
          checked_in_at,
          member_category,
          branches(name),
          service_sessions(title, starts_at)
        ''')
        .eq('member_id', user.id)
        .order('checked_in_at', ascending: false);

    return List<Map<String, dynamic>>.from(records);
  }

  Future<void> _refresh() async {
    final future = _loadTracked();

    setState(() {
      _historyFuture = future;
    });

    try {
      await future;
    } catch (_) {
      // The FutureBuilder displays the retry message.
    }
  }

  DateTime? _parseDate(String? value) {
    return value == null ? null : DateTime.tryParse(value)?.toUtc();
  }

  String _dateLabel(DateTime? date) {
    if (date == null) return 'Date unavailable';

    return '${date.day} ${_months[date.month - 1]} ${date.year}';
  }

  String _timeLabel(DateTime? date) {
    if (date == null) return 'Time unavailable';

    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$hour:$minute GMT';
  }

  Widget _historyCard(Map<String, dynamic> record) {
    final branch = record['branches'];
    final service = record['service_sessions'];

    final branchName = branch is Map
        ? branch['name'] as String? ?? 'Miracle Manna Branch'
        : 'Miracle Manna Branch';

    final serviceTitle = service is Map
        ? service['title'] as String? ?? 'Church service'
        : 'Church service';

    final serviceDate = service is Map
        ? _parseDate(service['starts_at'] as String?)
        : null;

    final checkedIn = _parseDate(record['checked_in_at'] as String?);
    final displayDate = serviceDate ?? checkedIn;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6FB),
                  borderRadius: BorderRadius.circular(15),
                ),
                child: Column(
                  children: [
                    Text(
                      displayDate?.day.toString().padLeft(2, '0') ?? '—',
                      style: const TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      displayDate == null
                          ? ''
                          : _months[displayDate.month - 1].toUpperCase(),
                      style: const TextStyle(
                        color: AppColors.primaryBlue,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      serviceTitle,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      branchName,
                      style: const TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      serviceDate == null
                          ? _dateLabel(displayDate)
                          : '${_dateLabel(serviceDate)} · '
                                '${_timeLabel(serviceDate)}',
                      style: const TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(height: 1, color: Color(0xFFEDF2F5)),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.check_circle_outline,
                size: 18,
                color: Color(0xFF25856A),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Checked in · ${_dateLabel(checkedIn)} · '
                  '${_timeLabel(checkedIn)}',
                  style: const TextStyle(
                    color: Color(0xFF25856A),
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openSearch() async {
    _searchOpen = true;
    try {
      await showMemberSearch(
        context,
        hint: 'Search attendance',
        loadItems: () async {
          final records = await _historyFuture;

          return records.map((record) {
            final branch = record['branches'];
            final service = record['service_sessions'];

            final branchName = branch is Map
                ? branch['name'] as String? ?? 'Church branch'
                : 'Church branch';

            final title = service is Map
                ? service['title'] as String? ?? 'Church service'
                : 'Church service';

            final serviceDate = service is Map
                ? _parseDate(service['starts_at'] as String?)
                : null;

            final checkedIn = _parseDate(record['checked_in_at'] as String?);

            return MemberSearchItem(
              title: title,
              subtitle:
                  '$branchName\n'
                  'Checked in · ${_dateLabel(checkedIn)} · '
                  '${_timeLabel(checkedIn)}',
              keywords: [
                if (serviceDate != null) memberSearchDate(serviceDate),
                if (checkedIn != null) memberSearchDate(checkedIn),
              ].join(' '),
              onSelected: () {
                showModalBottomSheet<void>(
                  context: context,
                  showDragHandle: true,
                  isScrollControlled: true,
                  useSafeArea: true,
                  backgroundColor: const Color(0xFFF5F9FC),
                  constraints: const BoxConstraints(maxWidth: 640),
                  builder: (_) {
                    return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
                      child: _historyCard(record),
                    );
                  },
                );
              },
            );
          }).toList();
        },
      );
    } finally {
      if (mounted) {
        _searchOpen = false;
        _refreshAutomatically();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final horizontalPadding = width > 680 ? (width - 640) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('My attendance'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Search attendance',
            onPressed: _openSearch,
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: MemberPageBackground(
        child: FutureBuilder<List<Map<String, dynamic>>>(
          future: _historyFuture,
          builder: (context, snapshot) {
            final updating = snapshot.connectionState != ConnectionState.done;
            if (updating && !snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        'We could not load your attendance history. Retrying automatically.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: AppColors.mutedText,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () => _refresh(),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              );
            }

            final records = snapshot.data ?? [];

            return RefreshIndicator(
              onRefresh: _refresh,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  16,
                  horizontalPadding,
                  40,
                ),
                itemCount: records.isEmpty ? 2 : records.length + 1,
                separatorBuilder: (_, _) => const SizedBox(height: 14),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (updating)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: LinearProgressIndicator(),
                            ),
                          const Text(
                            'Your attendance journey',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontSize: 26,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 8),
                          const Text(
                            'Your service check-ins, all in one place.',
                            style: TextStyle(
                              color: AppColors.mutedText,
                              fontSize: 14,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 18),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDFF1F8),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Text(
                              '${records.length} recorded '
                              '${records.length == 1 ? 'check-in' : 'check-ins'}',
                              style: const TextStyle(
                                color: AppColors.primaryBlue,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  if (records.isEmpty) {
                    return Container(
                      padding: const EdgeInsets.all(28),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: const Color(0xFFE4EDF2)),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.fact_check_outlined,
                            color: AppColors.primaryBlue,
                            size: 40,
                          ),
                          SizedBox(height: 16),
                          Text(
                            'No check-ins yet',
                            style: TextStyle(
                              color: AppColors.darkText,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            'Scan the church QR code when you arrive '
                            'for service. Your attendance will appear here.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: AppColors.mutedText,
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    );
                  }

                  return _historyCard(records[index - 1]);
                },
              ),
            );
          },
        ),
      ),
    );
  }
}
