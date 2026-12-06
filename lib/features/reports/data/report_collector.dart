import 'dart:convert';

typedef ReportPageLoader = Future<Map<String, dynamic>> Function(int page);

class CompleteReport {
  const CompleteReport(this.metadata, this.rows);
  final Map<String, dynamic> metadata;
  final List<Map<String, dynamic>> rows;
}

Future<CompleteReport> collectCompleteReport(
  ReportPageLoader load, {
  required bool Function() cancelled,
}) async {
  Map<String, dynamic>? first;
  String? signature;
  int? expected;
  final rows = <Map<String, dynamic>>[];
  final seen = <String>{};
  for (var page = 0; ; page++) {
    if (cancelled()) throw StateError('Printing cancelled.');
    final data = await load(page);
    if (cancelled()) throw StateError('Printing cancelled.');
    final checksum = data['checksum'];
    final count = int.tryParse(data['total_count']?.toString() ?? '');
    if (checksum is! String || checksum.isEmpty || count == null || count < 0) {
      throw StateError('Invalid report response. Reload the page.');
    }
    final current = jsonEncode([
      checksum,
      data['headers'],
      data['title'],
      data['note'],
      data['period'],
      data['report_type'],
    ]);
    if (signature != null && (signature != current || count != expected)) {
      throw StateError('The report changed while loading. Please print again.');
    }
    signature = current;
    expected = count;
    first ??= Map<String, dynamic>.from(data);
    final batch = List<Map<String, dynamic>>.from(data['rows'] as List);
    for (final row in batch) {
      final id = row['id'];
      if (id is! String || !seen.add(id)) {
        throw StateError(
          'The report changed while loading. Please print again.',
        );
      }
      rows.add(row);
    }
    if (rows.length == expected) return CompleteReport(first, rows);
    if (batch.isEmpty || rows.length > expected) {
      throw StateError('Could not load the complete report. Please try again.');
    }
  }
}
