class FinancePrintSection {
  const FinancePrintSection(this.title, this.headers, this.rows);
  final String title;
  final List<String> headers;
  final List<List<String>> rows;
}

class FinancePrintReport {
  FinancePrintReport({
    required this.title,
    required this.caption,
    required this.summary,
    required this.count,
    required this.sections,
  }) : generatedAt = DateTime.now().toUtc();
  final String title, caption, summary;
  final int count;
  final DateTime generatedAt;
  final List<FinancePrintSection> sections;
}

abstract class FinancePrintWindow {
  bool get isClosed;
  void progress(String message);
  void error(String message);
  void render(FinancePrintReport report);
}

String financePrintText(dynamic value) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? '-' : text;
}

int _number(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
String _money(int value) => 'GHS ${(value / 100).toStringAsFixed(2)}';
String _date(dynamic value) {
  final d = DateTime.tryParse(value?.toString() ?? '')?.toUtc();
  if (d == null) return '-';
  return '${d.day}/${d.month}/${d.year}'
      '${value.toString().contains('T') ? ' ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')} GMT' : ''}';
}

// Bound each row's height without dropping long descriptions or references.
List<List<String>> _continued(List<List<String>> rows) {
  final result = <List<String>>[];
  for (final row in rows) {
    final parts = row.map((text) {
      final chars = text.runes.toList();
      return [
        for (var i = 0; i < chars.length; i += 120)
          String.fromCharCodes(
            chars.sublist(i, i + 120 < chars.length ? i + 120 : chars.length),
          ),
      ];
    }).toList();
    var length = 1;
    for (final part in parts) {
      if (part.length > length) length = part.length;
    }
    for (var i = 0; i < length; i++) {
      result.add([
        for (var c = 0; c < row.length; c++)
          c == 0
              ? row[0]
              : i < parts[c].length
              ? parts[c][i]
              : '',
      ]);
    }
  }
  return result;
}

FinancePrintReport buildGivingPrintReport(
  List<Map<String, dynamic>> rows,
  String caption,
) {
  var live = 0, test = 0, pending = 0;
  for (final row in rows) {
    if (row['status'] == 'pending') pending++;
    if (row['status'] != 'confirmed') continue;
    if (row['environment'] == 'live') live += _number(row['amount_pesewas']);
    if (row['environment'] == 'test') test += _number(row['amount_pesewas']);
  }
  const fields = [
    'member_name',
    'member_phone',
    'branch_name',
    'category',
    'amount_pesewas',
    'status',
    'environment',
    'payment_method',
    'created_at',
    'confirmed_at',
    'provider_reference',
    'transfer_reference',
    'id',
  ];
  return FinancePrintReport(
    title: 'Giving payments',
    caption: caption,
    count: rows.length,
    summary:
        'Confirmed live giving: ${_money(live)} | Confirmed test payments: ${_money(test)} (excluded from live giving) | Pending: $pending. Date filter uses creation date.',
    sections: [
      FinancePrintSection(
        'Giving transactions',
        [
          '#',
          'Member',
          'Phone',
          'Branch',
          'Giving type',
          'Amount (GHS)',
          'Status',
          'Environment',
          'Method',
          'Created (GMT)',
          'Confirmed (GMT)',
          'Provider reference',
          'Transfer reference',
          'Transaction ID',
        ],
        _continued([
          for (var i = 0; i < rows.length; i++)
            [
              '${i + 1}',
              for (final field in fields)
                field == 'amount_pesewas'
                    ? _money(_number(rows[i][field]))
                    : field.endsWith('_at')
                    ? _date(rows[i][field])
                    : financePrintText(rows[i][field]),
            ],
        ]),
      ),
    ],
  );
}

FinancePrintReport buildLedgerPrintReport(
  List<Map<String, dynamic>> rows,
  String caption, {
  required bool voided,
}) {
  var income = 0, expenses = 0, giving = 0;
  for (final row in rows) {
    if (row['voided_at'] != null) continue;
    final amount = _number(row['amount_pesewas']);
    if (row['entry_type'] == 'income') income += amount;
    if (row['entry_type'] == 'expense') expenses += amount;
    if (row['source'] == 'giving') giving += amount;
  }
  const fields = [
    'entry_date',
    'branch_name',
    'entry_type',
    'category',
    'description',
    'amount_pesewas',
    'payment_method',
    'source',
    'recorded_by',
    'id',
    'voided_at',
    'void_reason',
  ];
  return FinancePrintReport(
    title: voided ? 'Voided ledger entries' : 'Income & expenses',
    caption: caption,
    count: rows.length,
    summary: voided
        ? 'Voided records only. Excluded from active income and expense totals. Date filter uses the void date.'
        : 'Total income: ${_money(income)} | Giving income: ${_money(giving)} (already included) | Total expenses: ${_money(expenses)} | Net income: ${_money(income - expenses)}. Giving uses confirmation date; manual entries use entry date. Net income is not a bank balance.',
    sections: [
      FinancePrintSection(
        voided ? 'Voided entries' : 'Active ledger',
        [
          '#',
          'Entry date',
          'Branch',
          'Type',
          'Category',
          'Description',
          'Amount (GHS)',
          'Method',
          'Source',
          'Recorded by',
          'Entry ID',
          'Voided (GMT)',
          'Void reason',
        ],
        _continued([
          for (var i = 0; i < rows.length; i++)
            [
              '${i + 1}',
              for (final field in fields)
                field == 'amount_pesewas'
                    ? _money(_number(rows[i][field]))
                    : field == 'entry_date' || field == 'voided_at'
                    ? _date(rows[i][field])
                    : financePrintText(rows[i][field]),
            ],
        ]),
      ),
    ],
  );
}
