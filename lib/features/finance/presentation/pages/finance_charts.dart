import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../core/utils/finance_format.dart';

class FinanceCharts extends StatelessWidget {
  const FinanceCharts({
    super.key,
    required this.months,
    required this.categories,
  });
  final List<Map<String, dynamic>> months;
  final List<Map<String, dynamic>> categories;
  static const incomeColor = Color(0xFF25856A);
  static const expenseColor = Color(0xFFC95757);

  Widget _panel(String title, Widget child) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0xFFE4EDF2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    var maximum = 0;
    for (final month in months) {
      maximum = math.max(
        maximum,
        math.max(
          financeNumber(month['income']),
          financeNumber(month['expense']),
        ),
      );
    }
    var categoryMaximum = 0;
    for (final category in categories) {
      categoryMaximum = math.max(
        categoryMaximum,
        financeNumber(category['amount']),
      );
    }
    final chart = _panel(
      'Income versus expenses',
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Wrap(
            spacing: 16,
            children: [
              Text('● Income', style: TextStyle(color: incomeColor)),
              Text('● Expenses', style: TextStyle(color: expenseColor)),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Largest monthly total: ${financeMoney(maximum)}',
            style: const TextStyle(fontSize: 12),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 200,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = math.max(
                  90.0,
                  constraints.maxWidth / math.max(months.length, 1),
                );
                return ListView(
                  scrollDirection: Axis.horizontal,
                  children: months.map((month) {
                    Widget bar(String key, Color color) {
                      final amount = financeNumber(month[key]);
                      return Tooltip(
                        message:
                            '${month['label']} · $key: ${financeMoney(amount)}',
                        child: Container(
                          width: 22,
                          height: maximum == 0 ? 0 : 150 * amount / maximum,
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: BorderRadius.circular(5),
                          ),
                        ),
                      );
                    }

                    return SizedBox(
                      width: width,
                      child: Column(
                        children: [
                          SizedBox(
                            height: 160,
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                bar('income', incomeColor),
                                const SizedBox(width: 6),
                                bar('expense', expenseColor),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            '${month['label']}',
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
    final breakdown = _panel(
      'Category breakdown',
      categories.isEmpty
          ? const Text('No active entries for these filters.')
          : Column(
              children: categories
                  .map(
                    (category) => Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${category['label']} (${category['type']})',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(financeMoney(category['amount'])),
                            ],
                          ),
                          const SizedBox(height: 8),
                          LinearProgressIndicator(
                            minHeight: 7,
                            backgroundColor: const Color(0xFFF1F7FA),
                            color: category['type'] == 'income'
                                ? incomeColor
                                : expenseColor,
                            value: categoryMaximum == 0
                                ? 0
                                : financeNumber(category['amount']) /
                                      categoryMaximum,
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 1100) {
          return Column(
            children: [chart, const SizedBox(height: 16), breakdown],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 3, child: chart),
            const SizedBox(width: 16),
            Expanded(flex: 2, child: breakdown),
          ],
        );
      },
    );
  }
}
