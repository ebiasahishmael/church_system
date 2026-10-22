import 'package:supabase_flutter/supabase_flutter.dart';

class AttendanceOverview {
  const AttendanceOverview({
    required this.total,
    required this.male,
    required this.female,
    required this.children,
  });

  final int total;
  final int male;
  final int female;
  final int children;

  factory AttendanceOverview.fromMap(Map<String, dynamic> data) {
    int numberValue(String key) {
      final value = data[key];

      if (value is int) return value;
      if (value is num) return value.toInt();

      return int.tryParse(value?.toString() ?? '') ?? 0;
    }

    return AttendanceOverview(
      total: numberValue('total'),
      male: numberValue('male'),
      female: numberValue('female'),
      children: numberValue('child'),
    );
  }
}

class AttendanceOverviewService {
  AttendanceOverviewService._();

  static Future<AttendanceOverview> load({
    required DateTime start,
    required DateTime end,
    String? branchId,
  }) async {
    final response = await Supabase.instance.client.rpc(
      'get_attendance_overview',
      params: {
        'p_start': start.toUtc().toIso8601String(),
        'p_end': end.toUtc().toIso8601String(),
        'p_branch_id': branchId,
      },
    );

    final rows = List<Map<String, dynamic>>.from(response as List);

    if (rows.isEmpty) {
      return const AttendanceOverview(
        total: 0,
        male: 0,
        female: 0,
        children: 0,
      );
    }

    return AttendanceOverview.fromMap(rows.first);
  }
}
