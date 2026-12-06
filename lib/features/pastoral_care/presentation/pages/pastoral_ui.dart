import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_colors.dart';

const careTypes = {
  'prayer': 'Prayer request',
  'visit': 'Visit',
  'follow_up': 'Follow-up',
};
const careStatuses = {
  'open': 'Open',
  'in_progress': 'In progress',
  'completed': 'Completed',
  'cancelled': 'Cancelled',
};
String careText(dynamic value, [String fallback = 'Not added']) {
  final text = value?.toString().trim() ?? '';
  return text.isEmpty ? fallback : text;
}

int careNumber(dynamic value) => int.tryParse(value?.toString() ?? '') ?? 0;
String careError(Object error) => error is PostgrestException
    ? error.message
    : 'We could not complete this request. Please try again.';
String careDate(dynamic value) {
  final d = DateTime.tryParse(value?.toString() ?? '');
  if (d == null) return 'No due date';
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

String careDateKey(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
InputDecoration careDecoration(String label) => InputDecoration(
  labelText: label,
  filled: true,
  fillColor: const Color(0xFFF4F8FA),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: const BorderSide(color: Color(0xFFE4EDF2)),
  ),
);
Widget carePanel(Widget child) => Container(
  padding: const EdgeInsets.all(22),
  decoration: BoxDecoration(
    color: Colors.white,
    borderRadius: BorderRadius.circular(22),
    border: Border.all(color: const Color(0xFFE4EDF2)),
  ),
  child: child,
);
Widget careBadge(String text, Color color) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
  decoration: BoxDecoration(
    color: color.withValues(alpha: 0.10),
    borderRadius: BorderRadius.circular(10),
  ),
  child: Text(
    text,
    style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
  ),
);
Color careStatusColor(String? status) => switch (status) {
  'completed' => const Color(0xFF25856A),
  'cancelled' => AppColors.mutedText,
  _ => AppColors.primaryBlue,
};
