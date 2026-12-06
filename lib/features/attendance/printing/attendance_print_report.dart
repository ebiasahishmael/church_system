class AttendancePrintSection {
  const AttendancePrintSection(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class AttendancePrintReport {
  AttendancePrintReport({
    required this.title,
    required this.caption,
    required this.count,
    required this.sections,
  }) : generatedAt = DateTime.now().toUtc();
  final String title, caption;
  final int count;
  final List<AttendancePrintSection> sections;
  final DateTime generatedAt;
  String get summary =>
      'One row per service check-in. Dates and times are in Ghana time (GMT).';
}

abstract class AttendancePrintWindow {
  bool get isClosed;
  void progress(String message);
  void error(String message);
  void render(AttendancePrintReport report);
}
