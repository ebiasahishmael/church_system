import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/attendance_overview_service.dart';
import '../widgets/attendance_register_table.dart';

class AdminAttendancePage extends StatefulWidget {
  const AdminAttendancePage({super.key});

  @override
  State<AdminAttendancePage> createState() => _AdminAttendancePageState();
}

class _AdminAttendancePageState extends State<AdminAttendancePage> {
  _AttendancePeriod selectedPeriod = _AttendancePeriod.week;
  DateTime selectedDate = DateTime.now().toUtc();

  late Future<_AttendanceDashboardData> _attendanceFuture;

  @override
  void initState() {
    super.initState();
    _attendanceFuture = _loadAttendance();
  }

  DateTime get _reportStart {
    final day = DateTime.utc(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );

    switch (selectedPeriod) {
      case _AttendancePeriod.day:
        return day;

      case _AttendancePeriod.week:
        return day.subtract(Duration(days: day.weekday % 7));

      case _AttendancePeriod.month:
        return DateTime.utc(day.year, day.month);

      case _AttendancePeriod.year:
        return DateTime.utc(day.year);
    }
  }

  DateTime get _reportEnd {
    switch (selectedPeriod) {
      case _AttendancePeriod.day:
        return _reportStart.add(const Duration(days: 1));

      case _AttendancePeriod.week:
        return _reportStart.add(const Duration(days: 7));

      case _AttendancePeriod.month:
        return DateTime.utc(_reportStart.year, _reportStart.month + 1);

      case _AttendancePeriod.year:
        return DateTime.utc(_reportStart.year + 1);
    }
  }

  Future<_AttendanceDashboardData> _loadAttendance() async {
    final overview = await AttendanceOverviewService.loadOverview(
      start: _reportStart,
      end: _reportEnd,
    );

    final trend = await AttendanceOverviewService.loadTrend(
      start: _reportStart,
      end: _reportEnd,
      period: selectedPeriod.name,
    );

    return _AttendanceDashboardData(overview: overview, trend: trend);
  }

  // void _refreshAttendance() {
  //   setState(() {
  //     _attendanceFuture = _loadAttendance();
  //   });
  // }

  Future<void> _selectDate() async {
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2024),
      lastDate: DateTime(2035),
    );

    if (pickedDate != null) {
      setState(() {
        selectedDate = pickedDate;
        _attendanceFuture = _loadAttendance();
      });
    }
  }

  String get periodLabel {
    switch (selectedPeriod) {
      case _AttendancePeriod.day:
        return 'Specific day';
      case _AttendancePeriod.week:
        return 'Weekly overview';
      case _AttendancePeriod.month:
        return 'Monthly overview';
      case _AttendancePeriod.year:
        return 'Yearly overview';
    }
  }

  String get formattedDate {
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

    return '${months[selectedDate.month - 1]} '
        '${selectedDate.day}, ${selectedDate.year}';
  }

  DateTime _startOfWeek(DateTime date) {
    final cleanDate = DateTime(date.year, date.month, date.day);

    return cleanDate.subtract(Duration(days: cleanDate.weekday % 7));
  }

  String _fullDate(DateTime date) {
    const weekdays = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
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

    return '${weekdays[date.weekday - 1]}, '
        '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String get reportingPeriod {
    switch (selectedPeriod) {
      case _AttendancePeriod.day:
        return _fullDate(selectedDate);

      case _AttendancePeriod.week:
        final startDate = _startOfWeek(selectedDate);
        final endDate = startDate.add(const Duration(days: 6));

        return '${_fullDate(startDate)} – ${_fullDate(endDate)}';

      case _AttendancePeriod.month:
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

        return '${months[selectedDate.month - 1]} ${selectedDate.year}';

      case _AttendancePeriod.year:
        return '${selectedDate.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<_AttendanceDashboardData>(
      future: _attendanceFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SelectableText(
                'Could not load attendance:\n\n${snapshot.error}',
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final currentSummary =
            snapshot.data?.overview ??
            const AttendanceOverview(total: 0, male: 0, female: 0, children: 0);

        final trend = snapshot.data?.trend ?? const <AttendanceTrendPoint>[];

        return SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Attendance overview',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 6),
              const Text(
                'Monitor service attendance across Miracle Manna Church.',
                style: TextStyle(color: AppColors.mutedText),
              ),
              const SizedBox(height: 24),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<_AttendancePeriod>(
                    segments: const [
                      ButtonSegment(
                        value: _AttendancePeriod.day,
                        label: Text('Day'),
                      ),
                      ButtonSegment(
                        value: _AttendancePeriod.week,
                        label: Text('Week'),
                      ),
                      ButtonSegment(
                        value: _AttendancePeriod.month,
                        label: Text('Month'),
                      ),
                      ButtonSegment(
                        value: _AttendancePeriod.year,
                        label: Text('Year'),
                      ),
                    ],
                    selected: {selectedPeriod},
                    onSelectionChanged: (selection) {
                      setState(() {
                        selectedPeriod = selection.first;
                        _attendanceFuture = _loadAttendance();
                      });
                    },
                  ),
                  OutlinedButton.icon(
                    onPressed: _selectDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(formattedDate),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF7FC),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_month_outlined,
                      color: AppColors.primaryBlue,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Currently viewing',
                            style: TextStyle(color: AppColors.mutedText),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            reportingPeriod,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),
              Text(periodLabel, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 12),
              Wrap(
                spacing: 16,
                runSpacing: 16,
                children: [
                  _AttendanceMetricCard(
                    title: 'Total attendance',
                    value: '${currentSummary.total}',
                    icon: Icons.groups_outlined,
                    color: AppColors.primaryBlue,
                  ),
                  _AttendanceMetricCard(
                    title: 'Male',
                    value: '${currentSummary.male}',
                    icon: Icons.person_outline,
                    color: AppColors.primaryBlue,
                  ),
                  _AttendanceMetricCard(
                    title: 'Female',
                    value: '${currentSummary.female}',
                    icon: Icons.person_outline,
                    color: AppColors.crossRed,
                  ),
                  _AttendanceMetricCard(
                    title: 'Children',
                    value: '${currentSummary.children}',
                    icon: Icons.child_care_outlined,
                    color: const Color(0xFFF0A93B),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: SizedBox(
                    height: 320,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          selectedPeriod == _AttendancePeriod.day
                              ? 'Attendance by service'
                              : 'Attendance trend',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Showing data for $reportingPeriod',
                          style: const TextStyle(color: AppColors.mutedText),
                        ),
                        const SizedBox(height: 24),
                        Expanded(
                          child: _AttendanceBarChart(
                            labels: trend.map((item) => item.label).toList(),
                            values: trend.map((item) => item.total).toList(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              AttendanceRegisterTable(
                key: ValueKey(
                  '${_reportStart.toIso8601String()}/${_reportEnd.toIso8601String()}',
                ),
                start: _reportStart,
                end: _reportEnd,
                periodLabel: reportingPeriod,
              ),
              const SizedBox(height: 24),
              Card(
                child: ListTile(
                  contentPadding: const EdgeInsets.all(20),
                  leading: const CircleAvatar(
                    backgroundColor: Color(0xFFE4F4FB),
                    child: Icon(
                      Icons.qr_code_scanner,
                      color: AppColors.primaryBlue,
                    ),
                  ),
                  title: const Text('Attendance source'),
                  subtitle: const Text(
                    'QR check-ins, manual check-ins, and corrected records '
                    'will be included in these reports.',
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

enum _AttendancePeriod { day, week, month, year }

class _AttendanceDashboardData {
  const _AttendanceDashboardData({required this.overview, required this.trend});

  final AttendanceOverview overview;
  final List<AttendanceTrendPoint> trend;
}

class _AttendanceMetricCard extends StatelessWidget {
  const _AttendanceMetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.15),
                child: Icon(icon, color: color),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(color: AppColors.mutedText),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AttendanceBarChart extends StatelessWidget {
  const _AttendanceBarChart({required this.labels, required this.values});

  final List<String> labels;
  final List<int> values;

  @override
  Widget build(BuildContext context) {
    var maximumValue = 1;

    for (final value in values) {
      if (value > maximumValue) {
        maximumValue = value;
      }
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: List.generate(values.length, (index) {
        final heightFactor = values[index] / maximumValue;

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  '${values[index]}',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedText,
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: FractionallySizedBox(
                      widthFactor: 0.7,
                      heightFactor: heightFactor,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: index == values.length - 1
                              ? AppColors.primaryBlue
                              : const Color(0xFFD9EEF7),
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  labels[index],
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedText,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
