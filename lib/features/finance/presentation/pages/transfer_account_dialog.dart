import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/theme/app_colors.dart';
import '../../data/transfer_accounts_service.dart';

class TransferAccountDialog extends StatefulWidget {
  const TransferAccountDialog({
    super.key,
    required this.branches,
    this.account,
    this.initialBranch,
  });
  final List<Map<String, dynamic>> branches;
  final Map<String, dynamic>? account;
  final String? initialBranch;
  @override
  State<TransferAccountDialog> createState() => _TransferAccountDialogState();
}

class _TransferAccountDialogState extends State<TransferAccountDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _provider, _name, _number, _instructions;
  String? _branch, _error;
  String _type = 'mobile_money';
  bool _enabled = true, _saving = false;
  @override
  void initState() {
    super.initState();
    final account = widget.account;
    _provider = TextEditingController(
      text: account?['provider_name'] as String? ?? '',
    );
    _name = TextEditingController(
      text: account?['account_name'] as String? ?? '',
    );
    _number = TextEditingController(
      text: account?['account_number'] as String? ?? '',
    );
    _instructions = TextEditingController(
      text: account?['instructions'] as String? ?? '',
    );
    _type = account?['account_type'] as String? ?? 'mobile_money';
    _enabled = account == null ? true : account['enabled'] == true;
    _branch =
        account?['branch_id'] as String? ??
        widget.initialBranch ??
        (widget.branches.length == 1
            ? widget.branches.first['id'] as String
            : null);
  }

  @override
  void dispose() {
    _provider.dispose();
    _name.dispose();
    _number.dispose();
    _instructions.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    filled: true,
    fillColor: const Color(0xFFF4F8FA),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: Color(0xFFE4EDF2)),
    ),
  );
  Future<void> _save() async {
    if (_saving) return;
    final errors = _form.currentState!.validateGranularly();
    if (errors.isNotEmpty) {
      await Scrollable.ensureVisible(
        errors.first.context,
        duration: const Duration(milliseconds: 250),
        alignment: 0.15,
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await TransferAccountsService.save({
        'branch_id': _branch,
        'account_type': _type,
        'provider_name': _provider.text.trim(),
        'account_name': _name.text.trim(),
        'account_number': _number.text.trim(),
        'instructions': _instructions.text.trim(),
        'enabled': _enabled,
      }, widget.account);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is PostgrestException
              ? error.message
              : 'Could not save the payment details. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.account == null
            ? 'Add transfer account'
            : 'Edit transfer account',
      ),
      content: SizedBox(
        width: 620,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Enabled accounts provide the transfer details shown to members of the selected branch.',
                  style: TextStyle(color: AppColors.mutedText, height: 1.5),
                ),
                const SizedBox(height: 20),
                DropdownButtonFormField<String>(
                  initialValue: _branch,
                  isExpanded: true,
                  decoration: _decoration('Branch'),
                  items: widget.branches
                      .map(
                        (b) => DropdownMenuItem(
                          value: b['id'] as String,
                          child: Text(
                            b['name'] as String,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  validator: (v) =>
                      v == null ? 'Please select a branch.' : null,
                  onChanged: _saving || widget.account?['branch_id'] != null
                      ? null
                      : (v) => setState(() => _branch = v),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  isExpanded: true,
                  decoration: _decoration('Account type'),
                  items: const [
                    DropdownMenuItem(
                      value: 'mobile_money',
                      child: Text('Mobile Money'),
                    ),
                    DropdownMenuItem(
                      value: 'bank',
                      child: Text('Bank account'),
                    ),
                  ],
                  onChanged: _saving ? null : (v) => setState(() => _type = v!),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _provider,
                  enabled: !_saving,
                  maxLength: 100,
                  textCapitalization: TextCapitalization.words,
                  decoration: _decoration('Provider / bank name'),
                  validator: (v) => (v?.trim().length ?? 0) < 2
                      ? 'Please enter the provider or bank name.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _name,
                  enabled: !_saving,
                  maxLength: 150,
                  textCapitalization: TextCapitalization.words,
                  decoration: _decoration('Registered account name'),
                  validator: (v) => (v?.trim().length ?? 0) < 2
                      ? 'Please enter the registered account name.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _number,
                  enabled: !_saving,
                  maxLength: 80,
                  keyboardType: _type == 'mobile_money'
                      ? TextInputType.phone
                      : TextInputType.text,
                  decoration: _decoration('Account / payment number').copyWith(
                    helperText:
                        'Enter exactly what members should copy, including any leading zero.',
                  ),
                  validator: (v) => (v?.trim().length ?? 0) < 3
                      ? 'Please enter the account or payment number.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _instructions,
                  enabled: !_saving,
                  maxLength: 1000,
                  minLines: 3,
                  maxLines: 5,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: _decoration('Transfer instructions (optional)'),
                ),
                const SizedBox(height: 16),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enabled for members'),
                  subtitle: const Text(
                    'Turn off to stop displaying these details in the mobile app.',
                  ),
                  value: _enabled,
                  onChanged: _saving
                      ? null
                      : (v) => setState(() => _enabled = v),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: SelectableText(
                      _error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check),
          label: Text(_saving ? 'Saving…' : 'Save details'),
        ),
      ],
    ),
  );
}
