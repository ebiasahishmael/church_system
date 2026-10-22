import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';

class FamilyDependantsPage extends StatefulWidget {
  const FamilyDependantsPage({super.key});

  @override
  State<FamilyDependantsPage> createState() => _FamilyDependantsPageState();
}

class _FamilyDependantsPageState extends State<FamilyDependantsPage> {
  late Future<List<Map<String, dynamic>>> _contactsFuture;

  @override
  void initState() {
    super.initState();
    _contactsFuture = _loadContacts();
  }

  Future<List<Map<String, dynamic>>> _loadContacts() async {
    final contacts = await Supabase.instance.client
        .from('member_dependants')
        .select()
        .eq('member_id', Supabase.instance.client.auth.currentUser!.id)
        .order('created_at');

    return List<Map<String, dynamic>>.from(contacts);
  }

  void _refreshContacts() {
    setState(() {
      _contactsFuture = _loadContacts();
    });
  }

  Future<void> _openContactForm([Map<String, dynamic>? contact]) async {
    final didSave = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _FamilyContactForm(contact: contact),
    );

    if (didSave == true) {
      _refreshContacts();
    }
  }

  Future<void> _deleteContact(Map<String, dynamic> contact) async {
    final name = contact['full_name'] as String? ?? 'this contact';

    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Remove contact?'),
        content: Text('Remove $name from your family and dependants list?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Remove'),
          ),
        ],
      ),
    );

    if (shouldDelete != true) return;

    await Supabase.instance.client
        .from('member_dependants')
        .delete()
        .eq('id', contact['id']);

    _refreshContacts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Family & dependants'),
        backgroundColor: AppColors.background,
        foregroundColor: const Color(0xFF173042),
        elevation: 0,
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openContactForm,
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add),
        label: const Text('Add contact'),
      ),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _contactsFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(
              child: Text('We could not load your family contacts.'),
            );
          }

          final contacts = snapshot.data ?? [];

          return RefreshIndicator(
            onRefresh: () async => _refreshContacts(),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 100),
              children: [
                const Text(
                  'Family & dependants',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF173042),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Add your spouse, children, dependants, or an emergency contact.',
                  style: TextStyle(color: Color(0xFF62747D)),
                ),
                const SizedBox(height: 24),
                if (contacts.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Column(
                      children: [
                        Icon(
                          Icons.family_restroom_outlined,
                          size: 42,
                          color: AppColors.primaryBlue,
                        ),
                        SizedBox(height: 12),
                        Text(
                          'No family contacts added yet',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF173042),
                          ),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Use “Add contact” to add a spouse or dependant.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Color(0xFF62747D)),
                        ),
                      ],
                    ),
                  )
                else
                  ...contacts.map((contact) {
                    final name =
                        contact['full_name'] as String? ?? 'Unnamed contact';
                    final relationship =
                        contact['relationship'] as String? ?? 'Dependant';
                    final phone = contact['phone'] as String? ?? '';

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 8,
                          ),
                          leading: const CircleAvatar(
                            backgroundColor: Color(0x1F1198CC),
                            child: Icon(
                              Icons.person_outline,
                              color: AppColors.primaryBlue,
                            ),
                          ),
                          title: Text(
                            name,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF173042),
                            ),
                          ),
                          subtitle: Text(
                            phone.isEmpty
                                ? relationship
                                : '$relationship · $phone',
                          ),
                          trailing: IconButton(
                            tooltip: 'Remove contact',
                            onPressed: () => _deleteContact(contact),
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                          ),
                          onTap: () => _openContactForm(contact),
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FamilyContactForm extends StatefulWidget {
  const _FamilyContactForm({this.contact});

  final Map<String, dynamic>? contact;

  @override
  State<_FamilyContactForm> createState() => _FamilyContactFormState();
}

class _FamilyContactFormState extends State<_FamilyContactForm> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;

  String? _relationship;
  bool _isSaving = false;

  static const _relationships = [
    'Spouse',
    'Child',
    'Dependant',
    'Parent',
    'Sibling',
    'Emergency contact',
    'Other',
  ];

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(
      text: widget.contact?['full_name'] as String? ?? '',
    );

    _phoneController = TextEditingController(
      text: widget.contact?['phone'] as String? ?? '',
    );

    _relationship = widget.contact?['relationship'] as String?;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  InputDecoration _decoration({required String label, required IconData icon}) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppColors.primaryBlue),
      filled: true,
      fillColor: const Color(0xFFF7FAFC),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.5),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    try {
      setState(() {
        _isSaving = true;
      });

      final supabase = Supabase.instance.client;

      final data = {
        'full_name': _nameController.text.trim(),
        'relationship': _relationship,
        'phone': _phoneController.text.trim(),
      };

      if (widget.contact == null) {
        await supabase.from('member_dependants').insert({
          ...data,
          'member_id': supabase.auth.currentUser!.id,
        });
      } else {
        await supabase
            .from('member_dependants')
            .update(data)
            .eq('id', widget.contact!['id']);
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } on PostgrestException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.contact != null;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Form(
            key: _formKey,
            child: Wrap(
              runSpacing: 16,
              children: [
                Text(
                  isEditing ? 'Edit contact' : 'Add family contact',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF173042),
                  ),
                ),
                TextFormField(
                  controller: _nameController,
                  textCapitalization: TextCapitalization.words,
                  decoration: _decoration(
                    label: 'Full name',
                    icon: Icons.person_outline,
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Enter a name.';
                    }
                    return null;
                  },
                ),
                DropdownButtonFormField<String>(
                  value: _relationship,
                  decoration: _decoration(
                    label: 'Relationship',
                    icon: Icons.family_restroom_outlined,
                  ),
                  items: _relationships
                      .map(
                        (relationship) => DropdownMenuItem(
                          value: relationship,
                          child: Text(relationship),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _relationship = value;
                    });
                  },
                  validator: (value) {
                    if (value == null) {
                      return 'Choose a relationship.';
                    }
                    return null;
                  },
                ),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: _decoration(
                    label: 'Phone number',
                    icon: Icons.phone_outlined,
                  ),
                ),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryBlue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(26),
                      ),
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : Text(isEditing ? 'Save changes' : 'Add contact'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
