typedef GroupPrintPageLoader = Future<Map<String, dynamic>> Function(int page);

Future<List<Map<String, dynamic>>> collectGroupPrintRows(
  GroupPrintPageLoader load, {
  required bool Function() cancelled,
}) async {
  final rows = <Map<String, dynamic>>[];
  final seen = <String>{};
  int? expected;

  for (var page = 0; ; page++) {
    if (cancelled()) {
      throw StateError('Printing cancelled.');
    }

    final data = await load(page);
    final count = int.tryParse(data['total_count'].toString());

    if (count == null || count < 0 || (expected != null && expected != count)) {
      throw StateError(
        'Records changed while preparing the report. Please try again.',
      );
    }

    expected = count;

    final batch = List<Map<String, dynamic>>.from(data['rows'] as List);

    for (final row in batch) {
      final key = '${row['record_source']}:${row['id']}';

      if (row['id'] == null || !seen.add(key)) {
        throw StateError(
          'Records changed while preparing the report. Please try again.',
        );
      }

      rows.add(row);
    }

    if (rows.length == expected) {
      return rows;
    }

    if (batch.isEmpty || rows.length > expected) {
      throw StateError('Could not load the complete report. Please try again.');
    }
  }
}
