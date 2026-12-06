import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_colors.dart';

const assetConditions = {
  'new': 'New',
  'good': 'Good',
  'fair': 'Fair',
  'poor': 'Poor',
  'unusable': 'Unusable',
};
const assetStatuses = {
  'in_use': 'In use',
  'in_storage': 'In storage',
  'maintenance': 'Under maintenance',
  'retired': 'Retired',
};
String assetText(dynamic value, [String fallback = 'Not added']) {
  final s = value?.toString().trim() ?? '';
  return s.isEmpty ? fallback : s;
}

int assetNumber(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
String assetError(Object error) => error is PostgrestException
    ? error.message
    : 'We could not complete this request. Please try again.';
String assetDate(dynamic value) {
  final d = DateTime.tryParse(value?.toString() ?? '');
  if (d == null) return 'Not added';
  const months = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  return '${d.day} ${months[d.month - 1]} ${d.year}';
}

String assetDateKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
InputDecoration assetDecoration(String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: const Color(0xFFF4F8FA),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFE4EDF2)),
  ),
);
Widget assetPanel(Widget child) => Container(
  padding: const EdgeInsets.all(22),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: const Color(0xFFE4EDF2)),
  ),
  child: child,
);
Color assetStatusColor(String? status) => switch (status) {
  'maintenance' => const Color(0xFFB78020),
  'retired' => AppColors.mutedText,
  'in_use' => const Color(0xFF25856A),
  _ => AppColors.primaryBlue,
};
Widget assetStatusBadge(String? status) {
  final color = assetStatusColor(status);
  return Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.10),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      assetStatuses[status] ?? 'Not added',
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}
