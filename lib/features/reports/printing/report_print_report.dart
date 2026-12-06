import '../data/report_collector.dart';

class ReportPrintSection {
  const ReportPrintSection(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class ReportPrintReport {
  const ReportPrintReport({
    required this.title,
    required this.caption,
    required this.summary,
    required this.count,
    required this.generatedAt,
    required this.sections,
  });
  final String title, caption, summary;
  final int count;
  final DateTime generatedAt;
  final List<ReportPrintSection> sections;
}

abstract class ReportPrintWindow {
  bool get isClosed;
  void progress(String message);
  void error(String message);
  void render(ReportPrintReport report);
}

String _text(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? '-' : text;
}

ReportPrintReport buildReportPrintReport(CompleteReport report, String scope) {
  final data = report.metadata;
  final headers = List<String>.from(data['headers'] as List);
  final metrics = List<Map<String, dynamic>>.from(data['metrics'] as List);
  final output = <List<String>>[];
  for (var i = 0; i < report.rows.length; i++) {
    final values = List<dynamic>.from(report.rows[i]['values'] as List);
    if (values.length != headers.length) {
      throw StateError('Report columns changed. Reload and try again.');
    }
    final parts = values.map((value) {
      final chars = _text(value).runes.toList();
      return [
        for (var n = 0; n < chars.length; n += 120)
          String.fromCharCodes(
            chars.sublist(n, n + 120 < chars.length ? n + 120 : chars.length),
          ),
      ];
    }).toList();
    var length = 1;
    for (final p in parts) {
      if (p.length > length) length = p.length;
    }
    for (var n = 0; n < length; n++) {
      output.add(['${i + 1}', for (final p in parts) n < p.length ? p[n] : '']);
    }
  }
  return ReportPrintReport(
    title: _text(data['title']),
    caption: '${_text(data['period'])} | $scope',
    summary:
        '${metrics.map((m) => '${m['label']}: ${m['value']}').join(' | ')}\n${_text(data['note'])}',
    count: report.rows.length,
    generatedAt:
        DateTime.tryParse(data['generated_at']?.toString() ?? '')?.toUtc() ??
        DateTime.now().toUtc(),
    sections: [
      ReportPrintSection('Summary table', ['#', ...headers], output),
    ],
  );
}
