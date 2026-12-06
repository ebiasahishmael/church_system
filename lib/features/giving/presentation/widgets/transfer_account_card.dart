import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/theme/app_colors.dart';

class TransferAccountCard extends StatelessWidget {
  const TransferAccountCard({
    super.key,
    required this.account,
    this.copyEnabled = true,
  });
  final Map<String, dynamic> account;
  final bool copyEnabled;

  String _text(String key, [String fallback = '']) {
    final value = account[key]?.toString().trim() ?? '';
    return value.isEmpty ? fallback : value;
  }

  Future<void> _copy(BuildContext context, String number) async {
    try {
      await Clipboard.setData(ClipboardData(text: number));
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Account number copied.')));
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not copy the number. You can select and copy it manually.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final type = _text('account_type').toLowerCase();
    final bank = type.contains('bank');
    final mobile = type.contains('mobile') || type.contains('momo');
    final number = _text('account_number');
    final instructions = _text('instructions');
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6FB),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  bank
                      ? Icons.account_balance_outlined
                      : Icons.phone_android_outlined,
                  color: AppColors.primaryBlue,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      bank
                          ? 'Bank transfer'
                          : mobile
                          ? 'Mobile Money'
                          : 'Transfer account',
                      style: const TextStyle(
                        color: AppColors.mutedText,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _text('provider_name', 'Payment account'),
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Account name',
            style: TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 5),
          SelectableText(
            _text('account_name', 'Not available'),
            style: const TextStyle(
              color: AppColors.darkText,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Account number',
            style: TextStyle(color: AppColors.mutedText, fontSize: 12),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: SelectableText(
                  number.isEmpty ? 'Not available' : number,
                  style: const TextStyle(
                    color: AppColors.primaryBlue,
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Copy account number',
                onPressed: number.isEmpty || !copyEnabled
                    ? null
                    : () => _copy(context, number),
                icon: const Icon(Icons.copy_outlined, size: 20),
                color: AppColors.primaryBlue,
              ),
            ],
          ),
          if (instructions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Text(
              instructions,
              style: const TextStyle(
                color: AppColors.mutedText,
                fontSize: 13,
                height: 1.6,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
