import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class MemberSearchItem {
  const MemberSearchItem({
    required this.title,
    required this.subtitle,
    required this.keywords,
    required this.onSelected,
  });

  final String title;
  final String subtitle;
  final String keywords;
  final VoidCallback onSelected;
}

Future<void> showMemberSearch(
  BuildContext context, {
  required String hint,
  required Future<List<MemberSearchItem>> Function() loadItems,
  ValueChanged<DateTime>? onDateSelected,
}) async {
  final result = await showSearch<MemberSearchItem?>(
    context: context,
    delegate: _MemberSearchDelegate(
      hint: hint,
      loadItems: loadItems,
      onDateSelected: onDateSelected,
    ),
  );

  if (!context.mounted) return;
  result?.onSelected();
}

String memberSearchDate(DateTime date) {
  final day = date.toUtc();

  const months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  final month = day.month.toString().padLeft(2, '0');
  final dayNumber = day.day.toString().padLeft(2, '0');

  return '${day.day} ${months[day.month - 1]} ${day.year} '
      '${day.year}-$month-$dayNumber '
      '$dayNumber/$month/${day.year}';
}

class _MemberSearchDelegate extends SearchDelegate<MemberSearchItem?> {
  _MemberSearchDelegate({
    required String hint,
    required this.loadItems,
    this.onDateSelected,
  }) : super(searchFieldLabel: hint);

  final Future<List<MemberSearchItem>> Function() loadItems;
  final ValueChanged<DateTime>? onDateSelected;

  late Future<List<MemberSearchItem>> _items = loadItems();

  @override
  ThemeData appBarTheme(BuildContext context) {
    return Theme.of(context).copyWith(
      scaffoldBackgroundColor: const Color(0xFFF5F9FC),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFEAF6FB),
        foregroundColor: AppColors.darkText,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
      ),
    );
  }

  @override
  Widget buildLeading(BuildContext context) {
    return IconButton(
      tooltip: 'Back',
      onPressed: () => close(context, null),
      icon: const Icon(Icons.arrow_back),
    );
  }

  @override
  List<Widget> buildActions(BuildContext context) {
    return [
      if (query.isNotEmpty)
        IconButton(
          tooltip: 'Clear search',
          onPressed: () => query = '',
          icon: const Icon(Icons.close),
        ),
      if (onDateSelected != null)
        IconButton(
          tooltip: 'Find a date',
          icon: const Icon(Icons.calendar_month_outlined),
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.now().toUtc(),
              firstDate: DateTime(2000),
              lastDate: DateTime(2100),
            );

            if (picked == null || !context.mounted) return;

            close(
              context,
              MemberSearchItem(
                title: '',
                subtitle: '',
                keywords: '',
                onSelected: () => onDateSelected!(picked),
              ),
            );
          },
        ),
    ];
  }

  @override
  Widget buildResults(BuildContext context) => _buildList(context);

  @override
  Widget buildSuggestions(BuildContext context) => _buildList(context);

  Widget _buildList(BuildContext context) {
    return FutureBuilder<List<MemberSearchItem>>(
      future: _items,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: () {
                _items = loadItems();
                showSuggestions(context);
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Could not load search. Retry'),
            ),
          );
        }

        final words = query.toLowerCase().trim().split(RegExp(r'\s+'));

        final results = (snapshot.data ?? []).where((item) {
          final text = '${item.title} ${item.subtitle} ${item.keywords}'
              .toLowerCase();

          return words.every(text.contains);
        }).toList();

        if (results.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(28),
              child: Text(
                'No results found.',
                style: TextStyle(color: AppColors.mutedText),
              ),
            ),
          );
        }

        final width = MediaQuery.sizeOf(context).width;
        final padding = width > 680 ? (width - 640) / 2 : 20.0;

        return ListView.separated(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(padding, 20, padding, 32),
          itemCount: results.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = results[index];

            return Material(
              color: Colors.white,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: const BorderSide(color: Color(0xFFE4EDF2)),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                title: Text(
                  item.title,
                  style: const TextStyle(
                    color: AppColors.darkText,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    item.subtitle,
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      height: 1.5,
                    ),
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: AppColors.primaryBlue,
                ),
                onTap: () => close(context, item),
              ),
            );
          },
        );
      },
    );
  }
}
