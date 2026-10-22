import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

class EventsPage extends StatefulWidget {
  const EventsPage({super.key});

  @override
  State<EventsPage> createState() => _EventsPageState();
}

class _EventsPageState extends State<EventsPage> {
  late DateTime selectedDate;
  late DateTime displayedMonth;
  late final Map<String, List<ChurchEvent>> eventsByDate;

  @override
  void initState() {
    super.initState();

    final today = _dateOnly(DateTime.now());
    final daysUntilSunday = (DateTime.sunday - today.weekday + 7) % 7;

    final nextSunday = today.add(
      Duration(days: daysUntilSunday == 0 ? 7 : daysUntilSunday),
    );

    selectedDate = nextSunday;
    displayedMonth = DateTime(nextSunday.year, nextSunday.month);

    eventsByDate = {
      _dateKey(nextSunday): const [
        ChurchEvent(
          title: 'Sunday First Service',
          time: '7:00 AM',
          location: 'Kumasi Branch',
          color: AppColors.primaryBlue,
        ),
        ChurchEvent(
          title: 'Sunday Second Service',
          time: '9:30 AM',
          location: 'Kumasi Branch',
          color: AppColors.accentYellow,
        ),
        //ChurchEvent(title: 'Saturday CTG', time: '7:00 AM', location: 'Kumasi Branch',color: AppColors.crossRed,),
      ],
      _dateKey(nextSunday.add(const Duration(days: 3))): const [
        ChurchEvent(
          title: 'Midweek Prayer Meeting',
          time: '6:00 PM',
          location: 'Sunyani Branch',
          color: AppColors.crossRed,
        ),
      ],
      _dateKey(nextSunday.add(const Duration(days: 6))): const [
        ChurchEvent(
          title: 'Youth Fellowship',
          time: '6:00 PM',
          location: 'Accra Branch',
          color: AppColors.primaryBlue,
        ),
      ],
    };
  }

  DateTime _dateOnly(DateTime date) {
    return DateTime(date.year, date.month, date.day);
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
  }

  void _selectDate(DateTime date) {
    setState(() {
      selectedDate = date;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Events',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(
            'Church Calendar',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 6),
          const Text(
            'Tap a date to view upcoming events.',
            style: TextStyle(color: AppColors.mutedText),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _CalendarHeader(
                    month: displayedMonth,
                    onPreviousMonth: () => _changeMonth(-1),
                    onNextMonth: () => _changeMonth(1),
                  ),
                  const SizedBox(height: 16),
                  const _WeekdayLabels(),
                  _CalendarGrid(
                    displayedMonth: displayedMonth,
                    selectedDate: selectedDate,
                    eventsByDate: eventsByDate,
                    onDateSelected: _selectDate,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            _formattedDate(selectedDate),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 12),
          if (selectedEvents.isEmpty)
            const _NoEventsCard()
          else
            ...selectedEvents.map((event) => _EventCard(event: event)),
        ],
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
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.all(16),
        leading: Container(
          width: 10,
          height: 48,
          decoration: BoxDecoration(
            color: event.color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        title: Text(event.title),
        subtitle: Text('${event.time} • ${event.location}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () {},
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
