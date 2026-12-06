class AssetPrintSection {
  const AssetPrintSection(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class AssetPrintReport {
  AssetPrintReport({
    required this.caption,
    required this.count,
    required this.summary,
    required this.sections,
    this.deleted = false,
  }) : generatedAt = DateTime.now().toUtc();
  final String caption, summary;
  final int count;
  final List<AssetPrintSection> sections;
  final DateTime generatedAt;
  final bool deleted;
  String get title =>
      deleted ? 'Deleted assets (recycle bin)' : 'Church asset register';
}

abstract class AssetPrintWindow {
  bool get isClosed;
  void progress(String message);
  void error(String message);
  void render(AssetPrintReport report);
}

String _text(dynamic value) {
  final s = value?.toString().trim() ?? '';
  return s.isEmpty ? '-' : s;
}

const _statuses = {
  'in_use': 'In use',
  'in_storage': 'In storage',
  'maintenance': 'Under maintenance',
  'retired': 'Retired',
};
const _conditions = {
  'new': 'New',
  'good': 'Good',
  'fair': 'Fair',
  'poor': 'Poor',
  'unusable': 'Unusable',
};
AssetPrintReport buildAssetPrintReport(
  List<Map<String, dynamic>> assets,
  String caption, {
  bool deleted = false,
}) {
  var total = 0, maintenance = 0, retired = 0;
  final rows = <List<String>>[];
  for (var i = 0; i < assets.length; i++) {
    final a = assets[i];
    final quantity = int.tryParse(a['quantity']?.toString() ?? '') ?? 0;
    total += quantity;
    if (a['status'] == 'maintenance') maintenance += quantity;
    if (a['status'] == 'retired') retired += quantity;
    final fields = [
      _text(a['asset_code']),
      _text(a['name']),
      _text(a['branch_name']),
      _text(a['category']),
      '$quantity',
      _conditions[a['condition']] ?? '-',
      _statuses[a['status']] ?? '-',
      _text(a['location']),
      _text(a['custodian']),
      _text(a['custodian_phone']),
      _text(a['serial_reference']),
      _text(a['acquired_on']),
      _text(a['notes']),
      if (deleted) _text(a['deleted_at']),
      if (deleted) _text(a['purge_after']),
    ];
    final parts = fields.map((v) {
      final chars = v.runes.toList();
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
      rows.add(['${i + 1}', for (final p in parts) n < p.length ? p[n] : '']);
    }
  }
  return AssetPrintReport(
    caption: caption,
    deleted: deleted,
    count: assets.length,
    summary:
        '${deleted ? 'DELETED RECORDS — excluded from active inventory. ' : ''}Matching asset records: ${assets.length} | Total units: $total | Under maintenance: $maintenance units | Retired: $retired units. Total units includes retired units. Long details continue on rows with the same number.',
    sections: [
      AssetPrintSection('Assets', [
        '#',
        'Asset code',
        'Name',
        'Branch',
        'Category',
        'Quantity',
        'Condition',
        'Status',
        'Location',
        'Custodian',
        'Phone',
        'Model / serial reference',
        'Acquired',
        'Notes',
        if (deleted) 'Deleted (GMT)',
        if (deleted) 'Removal due (GMT)',
      ], rows),
    ],
  );
}
