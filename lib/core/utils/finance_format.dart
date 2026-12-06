int financeNumber(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;

String financeMoney(dynamic value) {
  final amount = financeNumber(value);
  final whole = (amount.abs() ~/ 100).toString().replaceAllMapped(
    RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
    (m) => '${m[1]},',
  );
  return 'GH₵${amount < 0 ? '-' : ''}$whole.${(amount.abs() % 100).toString().padLeft(2, '0')}';
}

int? parseFinanceAmount(String text) {
  if (!RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(text.trim())) return null;
  final parts = text.trim().split('.');
  final value =
      int.parse(parts[0]) * 100 +
      (parts.length == 1 ? 0 : int.parse(parts[1].padRight(2, '0')));
  return value > 0 && value <= 999999999999 ? value : null;
}

String financeDate(dynamic input) {
  final date = input is DateTime
      ? input
      : DateTime.tryParse(input?.toString() ?? '');
  if (date == null) return 'Not recorded';
  return '${date.day}/${date.month}/${date.year}';
}
