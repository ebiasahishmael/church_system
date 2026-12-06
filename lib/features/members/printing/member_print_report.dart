enum MemberPrintLayout { fullTable, readable }

class MemberPrintSection {
  const MemberPrintSection(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class MemberPrintReport {
  const MemberPrintReport({
    required this.count,
    required this.search,
    required this.generatedAt,
    required this.layout,
    required this.sections,
  });
  final int count;
  final String search;
  final DateTime generatedAt;
  final MemberPrintLayout layout;
  final List<MemberPrintSection> sections;
}

String _text(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? '-' : text;
}

String _date(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? '-' : '${date.day}/${date.month}/${date.year}';
}

String _gender(dynamic value) => switch (value?.toString().toLowerCase()) {
  'male' => 'Male',
  'female' => 'Female',
  _ => '-',
};
String _family(dynamic input) {
  if (input is! List || input.isEmpty) return '-';
  return input
      .whereType<Map>()
      .map(
        (person) =>
            '${_text(person['name'])} (${_text(person['relationship'])}) - ${_text(person['phone'])}',
      )
      .join('\n');
}

// Continuation rows keep long addresses/groups/family details without truncating
// data or forcing a single table row to be taller than a printable page.
List<String> _chunks(String value) {
  final chars = value.runes.toList();
  if (chars.isEmpty) return ['-'];
  final chunks = <String>[];
  for (var start = 0; start < chars.length; start += 160) {
    final end = start + 160 < chars.length ? start + 160 : chars.length;
    chunks.add(String.fromCharCodes(chars.sublist(start, end)));
  }
  return chunks;
}

List<List<String>> _continuedRows(List<List<String>> data) {
  final rows = <List<String>>[];
  for (final row in data) {
    final parts = row.map(_chunks).toList();
    var count = 1;
    for (final p in parts) {
      if (p.length > count) count = p.length;
    }
    for (var index = 0; index < count; index++) {
      rows.add(
        List.generate(row.length, (column) {
          if (column == 0) return row[0];
          if (column == 1 && index > 0) {
            final name = index < parts[1].length
                ? parts[1][index]
                : parts[1].first;
            return '$name (continued)';
          }
          return index < parts[column].length ? parts[column][index] : '';
        }),
      );
    }
  }
  return rows;
}

MemberPrintReport buildMemberPrintReport(
  List<Map<String, dynamic>> members, {
  required String search,
  required MemberPrintLayout layout,
  DateTime? generatedAt,
}) {
  final data = <List<String>>[];
  for (var i = 0; i < members.length; i++) {
    final m = members[i];
    data.add([
      '${i + 1}',
      _text(m['full_name']),
      _text(m['branch_name']),
      _text(m['phone']),
      _text(m['email']),
      _date(m['date_of_birth']),
      _text(m['day_born']),
      _gender(m['gender']),
      _text(m['marital_status']),
      _text(m['occupation']),
      _text(m['residence']),
      _text(m['group_names']),
      _family(m['dependants']),
      m['record_source'] == 'manual' ? 'Manual' : 'App',
      switch (m['member_category']) {
        'male' => 'Male',
        'female' => 'Female',
        'child' => 'Child',
        _ => '-',
      },
    ]);
  }
  final sections = <MemberPrintSection>[];
  void section(String title, List<int> columns, List<String> headers) {
    sections.add(
      MemberPrintSection(
        title,
        headers,
        _continuedRows(
          data
              .map((row) => columns.map((index) => row[index]).toList())
              .toList(),
        ),
      ),
    );
  }

  if (layout == MemberPrintLayout.fullTable) {
    section('Member register', List.generate(15, (i) => i), [
      '#',
      'Member',
      'Branch',
      'Phone',
      'Email',
      'Date of birth',
      'Day born',
      'Gender',
      'Marital status',
      'Occupation / school',
      'Address',
      'Groups',
      'Family / dependants',
      'Record',
      'Attendance category',
    ]);
  } else {
    section(
      'Contact and registration',
      [0, 1, 2, 3, 4, 13],
      ['#', 'Member', 'Branch', 'Phone', 'Email', 'Record'],
    );
    section(
      'Personal details',
      [0, 1, 5, 6, 7, 8, 9, 10, 14],
      [
        '#',
        'Member',
        'Date of birth',
        'Day born',
        'Gender',
        'Marital status',
        'Occupation / school',
        'Address',
        'Attendance category',
      ],
    );
    section(
      'Church groups and family contacts',
      [0, 1, 2, 11, 12],
      ['#', 'Member', 'Branch', 'Groups', 'Family / dependants'],
    );
  }
  return MemberPrintReport(
    count: members.length,
    search: search,
    generatedAt: (generatedAt ?? DateTime.now()).toUtc(),
    layout: layout,
    sections: sections,
  );
}

abstract class MemberPrintWindow {
  bool get isClosed;
  void progress(String message);
  void error(String message);
  void render(MemberPrintReport report);
}
