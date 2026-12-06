import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/finance_ledger_service.dart';
import '../../../../core/utils/finance_format.dart';
import '../../../../core/utils/receipt_image_compressor.dart';

class FinanceEntryDialog extends StatefulWidget {
  const FinanceEntryDialog({
    super.key,
    required this.branches,
    this.initialBranch,
    this.entry,
  });
  final List<Map<String, dynamic>> branches;
  final String? initialBranch;
  final Map<String, dynamic>? entry;

  @override
  State<FinanceEntryDialog> createState() => _FinanceEntryDialogState();
}

class _FinanceEntryDialogState extends State<FinanceEntryDialog> {
  final _form = GlobalKey<FormState>();
  final _category = TextEditingController();
  final _description = TextEditingController();
  final _amount = TextEditingController();
  final _method = TextEditingController(text: 'Cash');
  late final String _id;
  String? _branch;
  String _type = 'income';
  DateTime _date = DateTime.now().toUtc();
  Uint8List? _bytes;
  bool _pdf = false;
  String? _fileName;
  String? _receiptReference;
  bool _saving = false;
  bool _picking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _id = entry?['id'] as String? ?? const Uuid().v4();
    if (entry != null) {
      _branch = entry['branch_id'] as String;
      _date = DateTime.parse(entry['entry_date'] as String);
      _type = entry['entry_type'] as String;
      _category.text = entry['category'] as String;
      _description.text = entry['description'] as String;
      _amount.text = financeMoney(
        entry['amount_pesewas'],
      ).replaceAll('GH₵', '').replaceAll(',', '');
      _method.text = entry['payment_method'] as String;
      _receiptReference = entry['receipt_path'] as String?;
      return;
    }

    _branch =
        widget.initialBranch ??
        (widget.branches.length == 1
            ? widget.branches.single['id'] as String
            : null);
  }

  @override
  void dispose() {
    _category.dispose();
    _description.dispose();
    _amount.dispose();
    _method.dispose();
    super.dispose();
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  Future<void> _pick() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await openFile(
        acceptedTypeGroups: [
          const XTypeGroup(
            label: 'Receipt image or PDF',
            extensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
            mimeTypes: [
              'image/jpeg',
              'image/png',
              'image/webp',
              'application/pdf',
            ],
            uniformTypeIdentifiers: [
              'public.jpeg',
              'public.png',
              'org.webmproject.webp',
              'com.adobe.pdf',
            ],
          ),
        ],
      );
      if (file == null) return;
      final pdf = file.name.toLowerCase().endsWith('.pdf');
      final length = await file.length();
      if (length > (pdf ? 2000000 : 5 * 1024 * 1024)) {
        throw StateError(
          pdf
              ? 'Choose a PDF no larger than 2 MB.'
              : 'Choose an original image no larger than 5 MB.',
        );
      }
      var bytes = await file.readAsBytes();
      if (pdf) {
        if (bytes.length < 5 ||
            String.fromCharCodes(bytes.take(5)) != '%PDF-') {
          throw StateError('This file is not a recognised PDF.');
        }
      } else {
        bytes = await compute(compressReceiptImage, bytes);
      }
      if (!mounted) return;
      setState(() {
        _bytes = bytes;
        _pdf = pdf;
        _fileName = file.name;
        _receiptReference = null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Could not prepare the attachment.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _pickDate() async {
    final today = DateTime.now().toUtc();
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (!mounted || date == null) return;
    setState(() => _date = DateTime.utc(date.year, date.month, date.day));
  }

  Future<void> _save() async {
    if (_saving || _picking || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_bytes != null && _receiptReference == null) {
        _receiptReference = await FinanceLedgerService.uploadReceipt(
          bytes: _bytes!,
          branchId: _branch!,
          isPdf: _pdf,
        );
      }
      if (widget.entry == null) {
        await FinanceLedgerService.create(
          id: _id,
          branchId: _branch!,
          date: _date,
          type: _type,
          category: _category.text.trim(),
          description: _description.text.trim(),
          amountPesewas: parseFinanceAmount(_amount.text)!,
          method: _method.text.trim(),
          receipt: _receiptReference,
        );
      } else {
        await FinanceLedgerService.edit(
          id: _id,
          date: _date,
          type: _type,
          category: _category.text.trim(),
          description: _description.text.trim(),
          amountPesewas: parseFinanceAmount(_amount.text)!,
          method: _method.text.trim(),
          receipt: _receiptReference,
          expectedUpdatedAt: widget.entry!['updated_at'] as String,
        );
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FunctionsHttpException catch (error) {
      final details = error.details;
      if (mounted) {
        setState(
          () => _error = details is Map
              ? details['error']?.toString() ?? 'Receipt upload failed.'
              : 'Receipt upload failed. Please try again.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Could not save. Retry without closing the form.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_picking,
    child: AlertDialog(
      title: Text(
        widget.entry == null ? 'Add income or expense' : 'Edit ledger entry',
      ),
      content: SizedBox(
        width: 540,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Confirmed live giving is included automatically. '
                  'Do not enter the same giving payment here again.',
                ),
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  initialValue: _branch,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Branch'),
                  items: widget.branches
                      .map(
                        (b) => DropdownMenuItem(
                          value: b['id'] as String,
                          child: Text(b['name'] as String),
                        ),
                      )
                      .toList(),
                  validator: (v) => v == null ? 'Select a branch.' : null,
                  onChanged: _saving || _picking || widget.entry != null
                      ? null
                      : (v) => setState(() {
                          _branch = v;
                          _receiptReference = null;
                        }),
                ),
                const SizedBox(height: 16),
                DropdownButtonFormField<String>(
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Entry type'),
                  items: const [
                    DropdownMenuItem(value: 'income', child: Text('Income')),
                    DropdownMenuItem(value: 'expense', child: Text('Expense')),
                  ],
                  onChanged: _saving ? null : (v) => setState(() => _type = v!),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _saving ? null : _pickDate,
                  icon: const Icon(Icons.calendar_today_outlined),
                  label: Text('Date: ${financeDate(_date)}'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _category,
                  enabled: !_saving,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Category',
                    hintText: 'e.g. Hall rental, donations, electricity',
                  ),
                  validator: _required,
                ),
                TextFormField(
                  controller: _description,
                  enabled: !_saving,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 1000,
                  decoration: const InputDecoration(labelText: 'Description'),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amount,
                  enabled: !_saving,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Amount (GHS)',
                    hintText: '150.00',
                  ),
                  validator: (v) => parseFinanceAmount(v ?? '') == null
                      ? 'Enter a positive amount, using at most two decimal places.'
                      : null,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _method,
                  enabled: !_saving,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Payment method',
                    hintText: 'Cash, Mobile Money or bank transfer',
                  ),
                  validator: _required,
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _saving || _picking ? null : _pick,
                  icon: const Icon(Icons.attach_file),
                  label: Text(
                    _picking
                        ? 'Preparing receipt…'
                        : _bytes == null
                        ? 'Attach receipt'
                        : 'Change receipt',
                  ),
                ),
                const Text(
                  'Images: max 100 KB after compression. PDFs: max 2 MB. '
                  'Stored privately in R2.',
                  style: TextStyle(fontSize: 12),
                ),
                if (_bytes == null && _receiptReference != null) ...[
                  const SizedBox(height: 10),
                  const Text(
                    'The current receipt will be kept unless you change or remove it.',
                  ),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() => _receiptReference = null),
                    child: const Text('Remove current receipt'),
                  ),
                ],
                if (_bytes != null) ...[
                  const SizedBox(height: 10),
                  Text('$_fileName · ${_bytes!.length} bytes'),
                  if (!_pdf)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Image.memory(
                        _bytes!,
                        height: 180,
                        fit: BoxFit.contain,
                      ),
                    ),
                  if (!_pdf)
                    const Text(
                      'Check that all receipt text is readable before saving.',
                      style: TextStyle(fontSize: 12),
                    ),
                  TextButton(
                    onPressed: _saving
                        ? null
                        : () => setState(() {
                            _bytes = null;
                            _fileName = null;
                            _receiptReference = null;
                          }),
                    child: const Text('Remove attachment'),
                  ),
                ],
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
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
          onPressed: _saving || _picking ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _picking ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save entry'),
        ),
      ],
    ),
  );
}
