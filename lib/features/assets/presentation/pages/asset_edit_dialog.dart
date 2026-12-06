import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../data/assets_service.dart';
import 'assets_ui.dart';

class AssetEditDialog extends StatefulWidget {
  const AssetEditDialog({
    super.key,
    required this.options,
    this.record,
    this.initialBranch,
  });
  final Map<String, dynamic> options;
  final Map<String, dynamic>? record;
  final String? initialBranch;
  @override
  State<AssetEditDialog> createState() => _AssetEditDialogState();
}

class _AssetEditDialogState extends State<AssetEditDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _code,
      _name,
      _category,
      _quantity,
      _location,
      _custodian,
      _phone,
      _serial,
      _notes;
  String? _branch, _error;
  String _condition = 'good', _status = 'in_use';
  DateTime? _acquired;
  bool _saving = false;
  List<Map<String, dynamic>> get _branches =>
      List<Map<String, dynamic>>.from(widget.options['branches'] as List);
  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _code = TextEditingController(text: r?['asset_code'] as String? ?? '');
    _name = TextEditingController(text: r?['name'] as String? ?? '');
    _category = TextEditingController(text: r?['category'] as String? ?? '');
    _quantity = TextEditingController(text: r?['quantity']?.toString() ?? '1');
    _location = TextEditingController(text: r?['location'] as String? ?? '');
    _custodian = TextEditingController(text: r?['custodian'] as String? ?? '');
    _phone = TextEditingController(
      text: r?['custodian_phone'] as String? ?? '',
    );
    _serial = TextEditingController(
      text: r?['serial_reference'] as String? ?? '',
    );
    _notes = TextEditingController(text: r?['notes'] as String? ?? '');
    _branch =
        r?['branch_id'] as String? ??
        widget.initialBranch ??
        (_branches.length == 1 ? _branches.first['id'] as String : null);
    _condition = r?['condition'] as String? ?? 'good';
    _status = r?['status'] as String? ?? 'in_use';
    _acquired = DateTime.tryParse(r?['acquired_on']?.toString() ?? '');
  }

  @override
  void dispose() {
    for (final c in [
      _code,
      _name,
      _category,
      _quantity,
      _location,
      _custodian,
      _phone,
      _serial,
      _notes,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now().toUtc();
    final date = _acquired ?? now;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(date.year, date.month, date.day),
      firstDate: DateTime(1800),
      lastDate: DateTime(now.year, now.month, now.day),
    );
    if (mounted && picked != null) setState(() => _acquired = picked);
  }

  Future<void> _save() async {
    if (_saving) return;
    final invalid = _form.currentState!.validateGranularly();
    if (invalid.isNotEmpty) {
      await Scrollable.ensureVisible(
        invalid.first.context,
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
      await AssetsService.save({
        'branch_id': _branch,
        'asset_code': _code.text.trim().toUpperCase(),
        'name': _name.text.trim(),
        'category': _category.text.trim(),
        'quantity': int.parse(_quantity.text.trim()),
        'condition': _condition,
        'status': _status,
        'location': _location.text.trim(),
        'custodian': _custodian.text.trim(),
        'custodian_phone': _phone.text.trim(),
        'serial_reference': _serial.text.trim(),
        'notes': _notes.text.trim(),
        'acquired_on': _acquired == null ? null : assetDateKey(_acquired!),
      }, widget.record);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) setState(() => _error = assetError(error));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _select(
    String label,
    String? value,
    Map<String, String> choices,
    ValueChanged<String?> change, {
    bool enabled = true,
  }) => DropdownButtonFormField<String>(
    key: ValueKey('$label-$value'),
    initialValue: value,
    isExpanded: true,
    decoration: assetDecoration(label),
    items: choices.entries
        .map(
          (e) => DropdownMenuItem(
            value: e.key,
            child: Text(e.value, overflow: TextOverflow.ellipsis),
          ),
        )
        .toList(),
    validator: (v) => v == null ? 'Please select $label.' : null,
    onChanged: _saving || !enabled ? null : change,
  );
  Widget _field(
    TextEditingController controller,
    String label,
    int max, {
    bool required = false,
  }) => TextFormField(
    controller: controller,
    enabled: !_saving,
    maxLength: max,
    textCapitalization: TextCapitalization.words,
    decoration: assetDecoration(label),
    validator: required
        ? (v) => (v?.trim().length ?? 0) < 2
              ? 'Please enter $label (at least two characters).'
              : null
        : null,
  );
  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving,
    child: AlertDialog(
      title: Text(
        widget.record == null ? 'Add church asset' : 'Edit church asset',
      ),
      content: SizedBox(
        width: 650,
        child: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Keep items with different conditions or locations in separate records.',
                  style: TextStyle(fontSize: 12, color: Colors.blueGrey),
                ),
                const SizedBox(height: 20),
                _select(
                  'Branch',
                  _branch,
                  {
                    for (final b in _branches)
                      b['id'] as String: b['name'] as String,
                  },
                  (v) => setState(() => _branch = v),
                  enabled: widget.record == null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _code,
                  enabled: !_saving && widget.record == null,
                  maxLength: 40,
                  textCapitalization: TextCapitalization.characters,
                  decoration: assetDecoration('Asset code').copyWith(
                    helperText: widget.record == null
                        ? 'Leave blank to generate a unique code.'
                        : 'The asset code is permanent.',
                  ),
                  validator: (v) {
                    final code = v?.trim() ?? '';
                    return code.isNotEmpty &&
                            !RegExp(
                              r'^[A-Za-z0-9][A-Za-z0-9_-]{1,39}$',
                            ).hasMatch(code)
                        ? 'Use 2–40 letters, numbers, hyphens or underscores.'
                        : null;
                  },
                ),
                const SizedBox(height: 16),
                _field(_name, 'Asset name', 150, required: true),
                const SizedBox(height: 16),
                _field(_category, 'Category', 80, required: true),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _quantity,
                  enabled: !_saving,
                  maxLength: 7,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: assetDecoration('Quantity'),
                  validator: (v) {
                    final n = int.tryParse(v?.trim() ?? '');
                    return n == null || n < 1 || n > 1000000
                        ? 'Enter a whole number between 1 and 1000000.'
                        : null;
                  },
                ),
                const SizedBox(height: 16),
                _select(
                  'Condition',
                  _condition,
                  assetConditions,
                  (v) => setState(() => _condition = v!),
                ),
                const SizedBox(height: 16),
                _select(
                  'Status',
                  _status,
                  assetStatuses,
                  (v) => setState(() => _status = v!),
                ),
                const SizedBox(height: 16),
                _field(_location, 'Location / room', 150, required: true),
                const SizedBox(height: 16),
                _field(
                  _custodian,
                  'Custodian / responsible person (optional)',
                  150,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _phone,
                  enabled: !_saving,
                  maxLength: 40,
                  keyboardType: TextInputType.phone,
                  decoration: assetDecoration('Custodian phone (optional)'),
                ),
                const SizedBox(height: 16),
                _field(_serial, 'Model / serial reference (optional)', 150),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _pickDate,
                      icon: const Icon(Icons.calendar_today_outlined),
                      label: Text(
                        _acquired == null
                            ? 'Acquisition date (optional)'
                            : assetDate(assetDateKey(_acquired!)),
                      ),
                    ),
                    if (_acquired != null)
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() => _acquired = null),
                        child: const Text('Clear date'),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _notes,
                  enabled: !_saving,
                  minLines: 3,
                  maxLines: 7,
                  maxLength: 4000,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: assetDecoration('Notes (optional)'),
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
          label: Text(_saving ? 'Saving…' : 'Save asset'),
        ),
      ],
    ),
  );
}
