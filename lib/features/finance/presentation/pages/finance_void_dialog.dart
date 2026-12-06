import 'package:flutter/material.dart';

class FinanceVoidDialog extends StatefulWidget {
  const FinanceVoidDialog({super.key});
  @override
  State<FinanceVoidDialog> createState() => _FinanceVoidDialogState();
}

class _FinanceVoidDialogState extends State<FinanceVoidDialog> {
  final _form = GlobalKey<FormState>();
  final _reason = TextEditingController();
  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Void this entry?'),
    content: SizedBox(
      width: 480,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'This entry will move to Voided entries for 30 days. '
              'It is excluded from totals and can be restored during that time. '
              'After 30 days it will be permanently deleted. Enter a reason below.',
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _reason,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Reason'),
              validator: (value) => (value?.trim().length ?? 0) < 3
                  ? 'Please enter a reason of at least 3 characters.'
                  : null,
            ),
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () {
          if (_form.currentState!.validate()) {
            Navigator.pop(context, _reason.text.trim());
          }
        },
        child: const Text('Void entry', style: TextStyle(color: Colors.red)),
      ),
    ],
  );
}
