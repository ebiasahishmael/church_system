import 'dart:async';
import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../shared/widgets/member_page_background.dart';
import '../../../../shared/widgets/member_search.dart';

class EventsPage extends StatefulWidget {
  const EventsPage({super.key, this.initialDate, this.isActive = true});

  final DateTime? initialDate;
  final bool isActive;

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> with WidgetsBindingObserver {
  late DateTime selectedDate;
  late DateTime displayedMonth;

  Map<String, List<ChurchEvent>> eventsByDate = {};
  bool _isLoading = false;
  String? _loadError;
  int _requestId = 0;
  Timer? _refreshTimer;
  bool _foreground = true;
  bool _searchOpen = false;
  bool _backgroundRefresh = false;
  String? _loadedMonth;
  String get _monthKey => '${displayedMonth.year}-${displayedMonth.month}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;

    final date = widget.initialDate ?? DateTime.now().toUtc();

    selectedDate = DateTime(date.year, date.month, date.day);
    displayedMonth = DateTime(date.year, date.month);

    _loadServices();
    _startAutoRefresh();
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
    if (!mounted ||
        !_foreground ||
        !widget.isActive ||
        _isLoading ||
        _searchOpen) {
      return;
    }
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;
    unawaited(_loadServices(silent: true));
  }

  @override
  void didUpdateWidget(covariant EventsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isActive && widget.isActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshAutomatically();
      });
    }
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

  String _time(DateTime date) {
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  Future<void> _loadServices({bool silent = false}) async {
    final requestId = ++_requestId;
    final month = displayedMonth;

    setState(() {
      _isLoading = true;
      _loadError = null;
      _backgroundRefresh = silent && _loadedMonth == _monthKey;
      if (!_backgroundRefresh) eventsByDate = {};
    });

    try {
      final start = DateTime.utc(month.year, month.month);
      final end = DateTime.utc(month.year, month.month + 1);

      final rows = await Supabase.instance.client
          .from('service_sessions')
          .select('title, starts_at, ends_at, branches(name)')
          .gte('starts_at', start.toIso8601String())
          .lt('starts_at', end.toIso8601String())
          .order('starts_at')
          .timeout(const Duration(seconds: 15));

      final loaded = <String, List<ChurchEvent>>{};

      for (final row in rows) {
        final startTime = DateTime.parse(row['starts_at'] as String).toUtc();
        final endTime = DateTime.parse(row['ends_at'] as String).toUtc();

        final branch = row['branches'];
        final branchName = branch is Map
            ? branch['name'] as String? ?? 'Church branch'
            : 'Church branch';

        final key = _dateKey(startTime);
        final dayEvents = loaded.putIfAbsent(key, () => []);

        dayEvents.add(
          ChurchEvent(
            title: row['title'] as String? ?? 'Church service',
            time: '${_time(startTime)}–${_time(endTime)} GMT',
            location: branchName,
            color: dayEvents.length.isEven
                ? AppColors.primaryBlue
                : AppColors.accentYellow,
          ),
        );
      }

      if (!mounted || requestId != _requestId) return;

      setState(() {
        eventsByDate = loaded;
        _loadedMonth = '${month.year}-${month.month}';
      });
    } catch (_) {
      if (!mounted || requestId != _requestId) return;

      setState(() {
        _loadError = 'Could not update the calendar. Retrying automatically.';
      });
    } finally {
      if (mounted && requestId == _requestId) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _dateKey(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }

  List<ChurchEvent> get selectedEvents {
    return eventsByDate[_dateKey(selectedDate)] ?? [];
  }

  void _changeMonth(int monthOffset) {
    setState(() {
      displayedMonth = DateTime(
        displayedMonth.year,
        displayedMonth.month + monthOffset,
      );

      selectedDate = DateTime(displayedMonth.year, displayedMonth.month, 1);
    });

    _loadServices();
  }

  void _selectDate(DateTime date) {
    setState(() {
      selectedDate = date;
    });
  }

  void _jumpToDate(DateTime date) {
    final monthChanged =
        displayedMonth.year != date.year || displayedMonth.month != date.month;

    setState(() {
      selectedDate = DateTime(date.year, date.month, date.day);
      displayedMonth = DateTime(date.year, date.month);
    });

    if (monthChanged) {
      _loadServices();
    }
  }

  Future<void> _openSearch() async {
    _searchOpen = true;
    try {
      await showMemberSearch(
        context,
        hint: 'Search events or dates',
        onDateSelected: _jumpToDate,
        loadItems: () async {
          final rows = await Supabase.instance.client
              .from('service_sessions')
              .select('title, starts_at, ends_at, branches(name)')
              .order('starts_at');

          return rows.map((row) {
            final start = DateTime.parse(row['starts_at'] as String).toUtc();
            final end = DateTime.parse(row['ends_at'] as String).toUtc();
            final branch = row['branches'];
            final branchName = branch is Map
                ? branch['name'] as String? ?? 'Church branch'
                : 'Church branch';

            return MemberSearchItem(
              title: row['title'] as String? ?? 'Church service',
              subtitle:
                  '${_formattedDate(start)} ${start.year}\n'
                  '${_time(start)}–${_time(end)} GMT · $branchName',
              keywords: memberSearchDate(start),
              onSelected: () => _jumpToDate(start),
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
    final horizontalPadding = width > 760 ? (width - 720) / 2 : 20.0;

    return Scaffold(
      backgroundColor: const Color(0xFFEAF6FB),
      appBar: AppBar(
        title: const Text('Events'),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Search events or dates',
            onPressed: _openSearch,
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: MemberPageBackground(
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            12,
            horizontalPadding,
            100,
          ),
          children: [
            const Text(
              'Church calendar',
              style: TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.6,
                color: AppColors.darkText,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              'Find a service. Make time to connect.',
              style: TextStyle(fontSize: 14, color: AppColors.mutedText),
            ),
            const SizedBox(height: 24),

            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: const Color(0xFFE4EDF2)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF153343).withValues(alpha: 0.035),
                    blurRadius: 24,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _CalendarHeader(
                    month: displayedMonth,
                    onPreviousMonth: () => _changeMonth(-1),
                    onNextMonth: () => _changeMonth(1),
                  ),
                  const SizedBox(height: 18),
                  const _WeekdayLabels(),
                  const SizedBox(height: 8),
                  _CalendarGrid(
                    displayedMonth: displayedMonth,
                    selectedDate: selectedDate,
                    eventsByDate: eventsByDate,
                    onDateSelected: _selectDate,
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),
            const Row(
              children: [
                Icon(Icons.circle, size: 6, color: AppColors.crossRed),
                SizedBox(width: 6),
                Text(
                  'Scheduled service',
                  style: TextStyle(fontSize: 11, color: AppColors.mutedText),
                ),
                Spacer(),
                Text(
                  'Times in GMT',
                  style: TextStyle(fontSize: 11, color: AppColors.mutedText),
                ),
              ],
            ),

            const SizedBox(height: 28),
            Text(
              _formattedDate(selectedDate),
              style: const TextStyle(
                fontSize: 19,
                height: 1.3,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.3,
                color: AppColors.darkText,
              ),
            ),
            const SizedBox(height: 14),

            if (_isLoading && !_backgroundRefresh)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_loadError != null && _loadedMonth != _monthKey)
              TextButton(
                onPressed: _loadServices,
                child: const Text(
                  'Could not load services. Retrying automatically. Try again',
                ),
              )
            else ...[
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(),
                ),
              if (_loadError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    _loadError!,
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 12,
                    ),
                  ),
                ),
              if (selectedEvents.isEmpty)
                const _NoEventsCard()
              else
                ...selectedEvents.map((event) => _EventCard(event: event)),
            ],
          ],
        ),
      ),
    );
  }

  String _formattedDate(DateTime date) {
    const weekdays = [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ];
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${weekdays[date.weekday % 7]}, ${months[date.month - 1]} ${date.day}';
  }
}

class _CalendarHeader extends StatelessWidget {
  const _CalendarHeader({
    required this.month,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });
  final DateTime month;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    return Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: onPreviousMonth,
          tooltip: 'Previous Month',
        ),
        Expanded(
          child: Text(
            '${months[month.month - 1]} ${month.year}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: onNextMonth,
          tooltip: 'Next Month',
        ),
      ],
    );
  }
}

class _WeekdayLabels extends StatelessWidget {
  const _WeekdayLabels();

  @override
  Widget build(BuildContext context) {
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: days.map((day) {
        return Expanded(
          child: Text(
            day,
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        );
      }).toList(),
    );
  }
}

class _CalendarGrid extends StatelessWidget {
  const _CalendarGrid({
    required this.displayedMonth,
    required this.selectedDate,
    required this.eventsByDate,
    required this.onDateSelected,
  });

  final DateTime displayedMonth;
  final DateTime selectedDate;
  final Map<String, List<ChurchEvent>> eventsByDate;
  final ValueChanged<DateTime> onDateSelected;

  String _dateKey(DateTime date) {
    return '${date.year}-${date.month}-${date.day}';
  }

  bool _isSameDate(DateTime first, DateTime second) {
    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  @override
  Widget build(BuildContext context) {
    final firstDayOfMonth = DateTime(
      displayedMonth.year,
      displayedMonth.month,
      1,
    );

    final numberOfDays = DateTime(
      displayedMonth.year,
      displayedMonth.month + 1,
      0,
    ).day;

    final emptyDaysBeforeMonth = firstDayOfMonth.weekday % 7;

    final calendarCells = <Widget>[
      ...List.generate(emptyDaysBeforeMonth, (_) => const SizedBox(height: 44)),
      ...List.generate(numberOfDays, (index) {
        final date = DateTime(
          displayedMonth.year,
          displayedMonth.month,
          index + 1,
        );

        return _CalendarDay(
          day: index + 1,
          isSelected: _isSameDate(date, selectedDate),
          isToday: _isSameDate(date, DateTime.now()),
          hasEvents: eventsByDate.containsKey(_dateKey(date)),
          onTap: () => onDateSelected(date),
        );
      }),
    ];

    return GridView.count(
      crossAxisCount: 7,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: calendarCells,
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({
    required this.day,
    required this.isSelected,
    required this.isToday,
    required this.hasEvents,
    required this.onTap,
  });

  final int day;
  final bool isSelected;
  final bool isToday;
  final bool hasEvents;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final backgroundColor = isSelected
        ? AppColors.primaryBlue
        : Colors.transparent;

    final textColor = isSelected ? Colors.white : AppColors.darkText;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 34,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(17),
              border: isToday && !isSelected
                  ? Border.all(color: AppColors.primaryBlue)
                  : null,
            ),
            child: Text(
              '$day',
              style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
            ),
          ),
          const SizedBox(height: 2),
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: hasEvents ? AppColors.crossRed : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});

  final ChurchEvent event;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: event.color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.church_outlined,
              color: event.color == AppColors.accentYellow
                  ? const Color(0xFFA77B08)
                  : event.color,
              size: 23,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.3,
                    fontWeight: FontWeight.w600,
                    color: AppColors.darkText,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  event.time,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.primaryBlue,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  event.location,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoEventsCard extends StatelessWidget {
  const _NoEventsCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(
              Icons.event_available_outlined,
              size: 42,
              color: AppColors.primaryBlue.withValues(alpha: 0.7),
            ),
            const SizedBox(height: 12),
            const Text(
              'No events scheduled for this day.',
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class ChurchEvent {
  const ChurchEvent({
    required this.title,
    required this.time,
    required this.location,
    required this.color,
  });

  final String title;
  final String time;
  final String location;
  final Color color;
}
