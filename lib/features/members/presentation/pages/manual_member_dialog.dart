import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../../../core/services/manual_member_service.dart';
import '../../../../core/services/r2_media_service.dart';
import '../../../../core/utils/avatar_image_compressor.dart';

class ManualMemberDialog extends StatefulWidget {
  const ManualMemberDialog({super.key, this.member});
  final Map<String, dynamic>? member;
  @override
  State<ManualMemberDialog> createState() => _ManualMemberDialogState();
}

class _FamilyFields {
  _FamilyFields([Map<String, dynamic>? data])
    : name = TextEditingController(text: data?['name'] as String? ?? ''),
      relationship = TextEditingController(
        text: data?['relationship'] as String? ?? '',
      ),
      phone = TextEditingController(text: data?['phone'] as String? ?? '');
  final TextEditingController name, relationship, phone;
  void dispose() {
    name.dispose();
    relationship.dispose();
    phone.dispose();
  }
}

class _ManualMemberDialogState extends State<ManualMemberDialog> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController(),
      _phone = TextEditingController(),
      _email = TextEditingController(),
      _occupation = TextEditingController(),
      _address = TextEditingController();
  final _family = <_FamilyFields>[];
  late final String _id;
  late Future<Map<String, dynamic>> _options;
  String? _branch, _category, _gender, _day, _marital, _photoPath;
  DateTime? _dob;
  final _groupIds = <String>{};
  Uint8List? _photo;
  bool _saving = false, _picking = false, _optionsReady = false;
  String? _error;
  static const _days = [
    'Sunday',
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
  ];
  static const _maritals = [
    'Single',
    'Married',
    'Engaged',
    'Divorced',
    'Widowed',
    'Prefer not to say',
  ];

  @override
  void initState() {
    super.initState();
    final m = widget.member;
    _id = m?['id'] as String? ?? const Uuid().v4();
    if (m != null) {
      _name.text = m['full_name'] as String? ?? '';
      _phone.text = m['phone'] as String? ?? '';
      _email.text = m['email'] as String? ?? '';
      _occupation.text = m['occupation'] as String? ?? '';
      _address.text = m['residence'] as String? ?? '';
      _branch = m['home_branch_id'] as String?;
      _category = m['member_category'] as String?;
      _gender = m['gender'] as String?;
      _dob = DateTime.tryParse(m['date_of_birth']?.toString() ?? '');
      _day = m['day_born'] as String?;
      _marital = m['marital_status'] as String?;
      _photoPath = m['avatar_path'] as String?;
      _groupIds.addAll(List<String>.from(m['group_ids'] ?? []));
      for (final value in (m['dependants'] as List? ?? [])) {
        _family.add(_FamilyFields(Map<String, dynamic>.from(value as Map)));
      }
    }
    _options = _loadOptions();
  }

  Future<Map<String, dynamic>> _loadOptions() async {
    final result = await ManualMemberService.options();
    final branches = List<Map<String, dynamic>>.from(
      result['branches'] as List,
    );
    if (_branch == null && branches.length == 1) {
      _branch = branches.single['id'] as String;
    }
    if (mounted) setState(() => _optionsReady = branches.isNotEmpty);
    return result;
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    _occupation.dispose();
    _address.dispose();
    for (final contact in _family) {
      contact.dispose();
    }
    super.dispose();
  }

  String? _required(String? value) =>
      (value?.trim().isEmpty ?? true) ? 'This field is required.' : null;
  String? _phoneValidator(String? value) =>
      RegExp(r'^\+233\d{9}$').hasMatch(value?.trim() ?? '')
      ? null
      : 'Use +233XXXXXXXXX.';
  Future<void> _pickDate() async {
    final today = DateTime.now().toUtc();
    final date = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(2000),
      firstDate: DateTime(1900),
      lastDate: DateTime(today.year, today.month, today.day),
    );
    if (!mounted || date == null) return;
    setState(() {
      _dob = date;
      _day = _days[date.weekday % 7];
    });
  }

  Future<void> _pickPhoto() async {
    setState(() => _picking = true);
    try {
      final file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 1200,
        imageQuality: 95,
      );
      if (file == null) return;
      if (await file.length() > 5 * 1024 * 1024) {
        throw StateError('Choose an original picture no larger than 5 MB.');
      }
      final bytes = await compute(
        compressAvatarImage,
        await file.readAsBytes(),
      );
      if (!mounted) return;
      setState(() {
        _photo = bytes;
        _photoPath = null;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Could not prepare the picture.',
        );
      }
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (_saving || _picking || !_optionsReady) return;
    final invalidFields = _form.currentState?.validateGranularly();
    if (invalidFields == null) return;
    if (invalidFields.isNotEmpty) {
      await Scrollable.ensureVisible(
        invalidFields.first.context,
        duration: const Duration(milliseconds: 300),
        alignment: 0.15,
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (_photo != null && _photoPath == null) {
        _photoPath = await ManualMemberService.uploadPhoto(_photo!, _branch!);
      }
      await ManualMemberService.save(
        _id,
        {
          'full_name': _name.text.trim(),
          'phone': _phone.text.trim(),
          'email': _email.text.trim(),
          'home_branch_id': _branch,
          'member_category': _category,
          'gender': _category == 'child' ? _gender : _category,
          'date_of_birth': _dob == null
              ? null
              : '${_dob!.year.toString().padLeft(4, '0')}-${_dob!.month.toString().padLeft(2, '0')}-${_dob!.day.toString().padLeft(2, '0')}',
          'day_born': _day,
          'marital_status': _marital,
          'occupation_or_school': _occupation.text.trim(),
          'residential_address': _address.text.trim(),
          'avatar_path': _photoPath,
          'dependants': _family
              .map(
                (f) => {
                  'name': f.name.text.trim(),
                  'relationship': f.relationship.text.trim(),
                  'phone': f.phone.text.trim(),
                },
              )
              .toList(),
        },
        _groupIds.toList(),
        widget.member?['updated_at'] as String?,
      );
      await R2MediaService.cleanupUnusedImages();
      if (!mounted) return;
      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } on FunctionsHttpException catch (error) {
      if (mounted) {
        setState(
          () => _error = error.details is Map
              ? (error.details as Map)['error']?.toString() ??
                    'Picture upload failed.'
              : 'Picture upload failed.',
        );
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is StateError
              ? error.message.toString()
              : 'Could not save. Please try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int maxLength = 150,
    int lines = 1,
    String? Function(String?)? validator,
    TextInputType? keyboard,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      enabled: !_saving,
      maxLength: maxLength,
      minLines: lines,
      maxLines: lines,
      keyboardType: keyboard,
      textCapitalization: keyboard == TextInputType.emailAddress
          ? TextCapitalization.none
          : TextCapitalization.words,
      decoration: InputDecoration(labelText: label, counterText: ''),
      validator: validator,
    ),
  );

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_saving && !_picking,
    child: AlertDialog(
      title: Text(
        widget.member == null ? 'Add church member' : 'Edit manual member',
      ),
      content: SizedBox(
        width: 680,
        height: MediaQuery.sizeOf(context).height * .68,
        child: FutureBuilder<Map<String, dynamic>>(
          future: _options,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: TextButton(
                  onPressed: () => setState(() => _options = _loadOptions()),
                  child: const Text(
                    'Could not load branches and groups. Retry',
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final branches = List<Map<String, dynamic>>.from(
              snapshot.data!['branches'] as List,
            );
            final groups = List<Map<String, dynamic>>.from(
              snapshot.data!['groups'] as List,
            );
            return Form(
              key: _form,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Register a member from their completed form. This creates a church record, '
                      'not a login account. A verified app account can be linked later.',
                    ),
                    const SizedBox(height: 20),
                    if (_photo != null)
                      Image.memory(_photo!, height: 100, fit: BoxFit.contain)
                    else if (_photoPath != null &&
                        widget.member?['avatar_url'] != null)
                      Image.network(
                        widget.member!['avatar_url'] as String,
                        height: 100,
                        fit: BoxFit.contain,
                        errorBuilder: (_, error, stack) =>
                            const Icon(Icons.person_outline, size: 64),
                      )
                    else
                      const Icon(Icons.person_outline, size: 64),
                    Wrap(
                      alignment: WrapAlignment.center,
                      children: [
                        TextButton.icon(
                          onPressed: _saving || _picking ? null : _pickPhoto,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(
                            _picking ? 'Preparing picture…' : 'Member picture',
                          ),
                        ),
                        if (_photo != null || _photoPath != null)
                          TextButton(
                            onPressed: _saving
                                ? null
                                : () => setState(() {
                                    _photo = null;
                                    _photoPath = null;
                                  }),
                            child: const Text('Remove picture'),
                          ),
                      ],
                    ),
                    const Center(
                      child: Text(
                        'Optional. Image would be compressed to max 70 KB.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                    const SizedBox(height: 16),
                    _field(
                      _name,
                      'Full name',
                      validator: (v) => (v?.trim().length ?? 0) < 2
                          ? 'Enter the full name.'
                          : null,
                    ),
                    _field(
                      _phone,
                      'Phone number (+233XXXXXXXXX)',
                      maxLength: 13,
                      keyboard: TextInputType.phone,
                      validator: _phoneValidator,
                    ),
                    _field(
                      _email,
                      'Email (optional)',
                      maxLength: 254,
                      keyboard: TextInputType.emailAddress,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        return RegExp(
                              r'^[^\s@]+@[^\s@]+\.[^\s@]+$',
                            ).hasMatch(v.trim())
                            ? null
                            : 'Enter a valid email address.';
                      },
                    ),
                    DropdownButtonFormField<String>(
                      initialValue: _branch,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Branch'),
                      items: branches
                          .map(
                            (b) => DropdownMenuItem(
                              value: b['id'] as String,
                              child: Text(b['name'] as String),
                            ),
                          )
                          .toList(),
                      validator: (v) => v == null ? 'Select a branch.' : null,
                      onChanged: _saving
                          ? null
                          : (v) => setState(() {
                              _branch = v;
                              if (_photo != null || widget.member == null) {
                                _photoPath = null;
                              }
                            }),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _category,
                      decoration: const InputDecoration(
                        labelText: 'Attendance category',
                      ),
                      items: const [
                        DropdownMenuItem(value: 'male', child: Text('Male')),
                        DropdownMenuItem(
                          value: 'female',
                          child: Text('Female'),
                        ),
                        DropdownMenuItem(value: 'child', child: Text('Child')),
                      ],
                      validator: (v) =>
                          v == null ? 'Select an attendance category.' : null,
                      onChanged: _saving
                          ? null
                          : (v) => setState(() => _category = v),
                    ),
                    if (_category == 'child') ...[
                      const SizedBox(height: 16),
                      DropdownButtonFormField<String>(
                        initialValue: _gender,
                        decoration: const InputDecoration(
                          labelText: 'Child gender (optional)',
                        ),
                        items: const [
                          DropdownMenuItem(value: 'male', child: Text('Male')),
                          DropdownMenuItem(
                            value: 'female',
                            child: Text('Female'),
                          ),
                        ],
                        onChanged: _saving
                            ? null
                            : (v) => setState(() => _gender = v),
                      ),
                    ],
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _saving ? null : _pickDate,
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(
                            _dob == null
                                ? 'Date of birth (optional)'
                                : '${_dob!.day}/${_dob!.month}/${_dob!.year}',
                          ),
                        ),
                        if (_dob != null)
                          TextButton(
                            onPressed: _saving
                                ? null
                                : () => setState(() => _dob = null),
                            child: const Text('Clear date'),
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      key: ValueKey('day-$_day-$_dob'),
                      initialValue: _day,
                      decoration: InputDecoration(
                        labelText: 'Day born',
                        helperText: _dob == null
                            ? null
                            : 'Calculated from date of birth.',
                      ),
                      items: _days
                          .map(
                            (d) => DropdownMenuItem(value: d, child: Text(d)),
                          )
                          .toList(),
                      onChanged: _saving || _dob != null
                          ? null
                          : (v) => setState(() => _day = v),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      initialValue: _marital,
                      decoration: const InputDecoration(
                        labelText: 'Marital status (optional)',
                      ),
                      items: {..._maritals, ?_marital}
                          .map(
                            (s) => DropdownMenuItem(value: s, child: Text(s)),
                          )
                          .toList(),
                      onChanged: _saving
                          ? null
                          : (v) => setState(() => _marital = v),
                    ),
                    const SizedBox(height: 16),
                    _field(_occupation, 'Occupation / school', maxLength: 200),
                    _field(
                      _address,
                      'Residential address',
                      maxLength: 500,
                      lines: 3,
                    ),
                    const Text(
                      'Church groups',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (groups.isEmpty)
                      const Text('No church groups have been added yet.'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: groups.map((g) {
                        final id = g['id'] as String;
                        return FilterChip(
                          label: Text(g['name'] as String),
                          selected: _groupIds.contains(id),
                          onSelected: _saving
                              ? null
                              : (selected) => setState(() {
                                  if (selected) {
                                    _groupIds.add(id);
                                  } else {
                                    _groupIds.remove(id);
                                  }
                                }),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Family & dependants',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const Text(
                      'Add a spouse, dependant or other family contact when supplied on the form.',
                    ),
                    ..._family.asMap().entries.map((entry) {
                      final f = entry.value;
                      return Card(
                        key: ValueKey(f),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      'Family contact ${entry.key + 1}',
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Remove contact',
                                    onPressed: _saving
                                        ? null
                                        : () => setState(() {
                                            _family.remove(f);
                                            WidgetsBinding.instance
                                                .addPostFrameCallback((_) {
                                                  f.dispose();
                                                });
                                          }),
                                    icon: const Icon(Icons.close),
                                  ),
                                ],
                              ),
                              _field(f.name, 'Full name', validator: _required),
                              _field(
                                f.relationship,
                                'Relationship (e.g. Spouse, Son, Daughter)',
                                maxLength: 60,
                                validator: _required,
                              ),
                              _field(
                                f.phone,
                                'Phone (+233XXXXXXXXX)',
                                maxLength: 13,
                                keyboard: TextInputType.phone,
                                validator: _phoneValidator,
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                    if (_family.length < 20)
                      TextButton.icon(
                        onPressed: _saving
                            ? null
                            : () =>
                                  setState(() => _family.add(_FamilyFields())),
                        icon: const Icon(Icons.person_add_outlined),
                        label: const Text('Add family contact'),
                      ),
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
            );
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving || _picking ? null : () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving || _picking || !_optionsReady ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save member'),
        ),
      ],
    ),
  );
}
