class GroupPrintSection {
  const GroupPrintSection(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class GroupPrintReport {
  GroupPrintReport({
    required this.title,
    required this.caption,
    required this.count,
    required this.sections,
  }) : generatedAt = DateTime.now().toUtc();
  final String title, caption;
  final int count;
  final List<GroupPrintSection> sections;
  final DateTime generatedAt;
  String get summary =>
      'Group member list. Long details continue on additional rows with the same member number.';
}

abstract class GroupPrintWindow {
  bool get isClosed;
  void progress(String message);
  void error(String message);
  void render(GroupPrintReport report);
}

String _text(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? '-' : text;
}

GroupPrintReport buildGroupPrintReport(
  List<Map<String, dynamic>> members, {
  required String groupName,
  required String scope,
  required String search,
}) {
  final rows = <List<String>>[];
  for (var i = 0; i < members.length; i++) {
    final m = members[i];
    final values = [
      _text(m['full_name']),
      _text(m['branch_name']),
      _text(m['phone']),
      _text(m['email']),
      m['record_source'] == 'manual' ? 'Manual registration' : 'App member',
    ];
    final parts = values.map((value) {
      final chars = value.runes.toList();
      return [
        for (var start = 0; start < chars.length; start += 160)
          String.fromCharCodes(
            chars.sublist(
              start,
              start + 160 < chars.length ? start + 160 : chars.length,
            ),
          ),
      ];
    }).toList();
    var count = 1;
    for (final p in parts) {
      if (p.length > count) count = p.length;
    }
    for (var n = 0; n < count; n++) {
      rows.add(['${i + 1}', for (final p in parts) n < p.length ? p[n] : '']);
    }
  }
  return GroupPrintReport(
    title: '$groupName - Members',
    caption:
        '$scope | ${search.isEmpty ? 'All group members you can access' : 'Search: $search'}',
    count: members.length,
    sections: [
      GroupPrintSection('Group members', [
        '#',
        'Member',
        'Branch',
        'Phone',
        'Email',
        'Registration',
      ], rows),
    ],
  );
}
