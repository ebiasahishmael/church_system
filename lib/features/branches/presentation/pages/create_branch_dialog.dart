import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class CreateBranchDialog extends StatefulWidget {
  const CreateBranchDialog({super.key});

  @override
  State<CreateBranchDialog> createState() => _CreateBranchDialogState();
}

class _CreateBranchDialogState extends State<CreateBranchDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  final _codeController = TextEditingController();

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _cityController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter the $label.';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await Supabase.instance.client.rpc(
        'create_church_branch',
        params: {
          'p_name': _nameController.text.trim(),
          'p_city': _cityController.text.trim(),
          'p_code': _codeController.text.trim().toLowerCase(),
        },
      );

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error is PostgrestException
            ? error.message
            : 'Could not create the branch. Please try again.';
      });
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('Add branch'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _nameController,
                    enabled: !_saving,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Branch name',
                      hintText: 'Example: Tamale Branch',
                      counterText: '',
                    ),
                    validator: (value) => _required(value, 'branch name'),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _cityController,
                    enabled: !_saving,
                    maxLength: 100,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'City',
                      hintText: 'Example: Tamale',
                      counterText: '',
                    ),
                    validator: (value) => _required(value, 'city'),
                  ),
                  const SizedBox(height: 18),
                  TextFormField(
                    controller: _codeController,
                    enabled: !_saving,
                    maxLength: 40,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _save(),
                    decoration: const InputDecoration(
                      labelText: 'Permanent branch code',
                      hintText: 'Example: Tamale',
                      counterText: '',
                    ),
                    validator: (value) {
                      final code = value?.trim().toLowerCase() ?? '';
                      if (code.length < 2 ||
                          code.length > 40 ||
                          !RegExp(r'^[a-z0-9]+(-[a-z0-9]+)*$').hasMatch(code)) {
                        return 'Use 2–40 letters/numbers, with single hyphens between words.';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'The branch code is permanent and identifies its attendance QR. '
                    'You can edit the branch name and city later.',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Colors.blueGrey,
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: Text(_saving ? 'Creating…' : 'Create branch'),
          ),
        ],
      ),
    );
  }
}
