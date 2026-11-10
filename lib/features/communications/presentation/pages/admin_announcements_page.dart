import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import 'package:image_picker/image_picker.dart';
import '../../../../shared/widgets/announcement_image_preview.dart';
import 'package:flutter/foundation.dart';

import '../../../../core/utils/announcement_image_compressor.dart';

class AdminAnnouncementsPage extends StatefulWidget {
  const AdminAnnouncementsPage({super.key});

  @override
  State<AdminAnnouncementsPage> createState() => _AdminAnnouncementsPageState();
}

class _AdminAnnouncementsPageState extends State<AdminAnnouncementsPage> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _messageController = TextEditingController();
  final _locationController = TextEditingController();
  final _imageController = TextEditingController();
  final _scrollController = ScrollController();
  final _announcementsKey = GlobalKey();

  late Future<List<Map<String, dynamic>>> _branchesFuture;

  String? _branchId;
  DateTime? _date;
  TimeOfDay _time = const TimeOfDay(hour: 7, minute: 0);
  bool _saving = false;

  bool _canPublishChurchWide = false;
  String? _assignedBranchId;

  Uint8List? _imageBytes;
  String? _imageName;
  String? _imageMime;
  String? _imageExtension;
  bool _pickingImage = false;

  late Future<List<Map<String, dynamic>>> _announcementsFuture;

  String? _editingId;
  String? _existingImagePath;

  @override
  void initState() {
    super.initState();
    _branchesFuture = _loadBranches();
    _announcementsFuture = _loadAnnouncements();
  }

  Future<List<Map<String, dynamic>>> _loadBranches() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in again.');
    }

    final profile = await client
        .from('profiles')
        .select('role, home_branch_id')
        .eq('id', user.id)
        .single();

    final isSuperAdmin = profile['role'] == 'super_admin';
    final branchId = profile['home_branch_id'] as String?;

    if (!isSuperAdmin && branchId == null) {
      throw StateError('Your account has no assigned branch.');
    }

    var query = client.from('branches').select('id, name');

    if (!isSuperAdmin) {
      query = query.eq('id', branchId!);
    }

    final rows = await query.order('name');

    _canPublishChurchWide = isSuperAdmin;
    _assignedBranchId = branchId;

    if (!isSuperAdmin) {
      _branchId = branchId;
    }

    return List<Map<String, dynamic>>.from(rows);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _messageController.dispose();
    _locationController.dispose();
    _imageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  InputDecoration _decoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Color(0xFFE2E8ED)),
      ),
    );
  }

  String? _required(String? value) {
    return value == null || value.trim().isEmpty
        ? 'This field is required.'
        : null;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now().toUtc();

    final picked = await showDatePicker(
      context: context,
      initialDate: _date ?? DateTime(now.year, now.month, now.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked == null || !mounted) return;

    setState(() {
      _date = DateTime(picked.year, picked.month, picked.day);
    });
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);

    if (picked == null || !mounted) return;

    setState(() {
      _time = picked;
    });
  }

  Future<void> _attachImage() async {
    if (_saving || _pickingImage) return;

    setState(() {
      _pickingImage = true;
    });

    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);

      if (image == null) return;

      final originalBytes = await image.readAsBytes();

      if (originalBytes.length > 5 * 1024 * 1024) {
        throw StateError('Choose an original image smaller than 5 MB.');
      }

      final compressedBytes = await compute(
        compressAnnouncementImage,
        originalBytes,
      );

      if (!mounted) return;

      setState(() {
        _imageBytes = compressedBytes;
        _imageName =
            'Compressed image · '
            '${(compressedBytes.length / 1000).toStringAsFixed(1)} KB';
        _imageMime = 'image/jpeg';
        _imageExtension = 'jpg';
        _imageController.clear();
      });
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is StateError
                ? error.message.toString()
                : 'Could not process the image. Please try another.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _pickingImage = false;
        });
      }
    }
  }

  void _scrollToAnnouncements() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      final listContext = _announcementsKey.currentContext;
      if (listContext == null) return;

      Scrollable.ensureVisible(
        listContext,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
        alignment: 0,
      );
    });
  }

  Future<void> _publish() async {
    if (_saving || !_formKey.currentState!.validate()) return;

    if (_date == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select the announcement date.')),
      );
      return;
    }

    final startsAt = DateTime.utc(
      _date!.year,
      _date!.month,
      _date!.day,
      _time.hour,
      _time.minute,
    );

    setState(() {
      _saving = true;
    });

    try {
      String imagePath = _imageController.text.trim();

      if (imagePath.isEmpty) {
        imagePath = _existingImagePath ?? '';
      }

      if (_imageBytes != null) {
        final client = Supabase.instance.client;
        final userId = client.auth.currentUser!.id;

        final path =
            '$userId/${DateTime.now().microsecondsSinceEpoch}.$_imageExtension';

        await client.storage
            .from('announcement-images')
            .uploadBinary(
              path,
              _imageBytes!,
              fileOptions: FileOptions(contentType: _imageMime, upsert: false),
            );

        imagePath = 'storage:$path';
      }
      final values = {
        'branch_id': _branchId,
        'title': _titleController.text.trim(),
        'message': _messageController.text.trim(),
        'location': _locationController.text.trim(),
        'image_path': imagePath,
        'starts_at': startsAt.toIso8601String(),
        'published': true,
      };

      final wasEditing = _editingId != null;

      if (wasEditing) {
        final updated = await Supabase.instance.client
            .from('announcements')
            .update(values)
            .eq('id', _editingId!)
            .select('id');

        if (updated.isEmpty) {
          throw StateError('The announcement could not be updated.');
        }
      } else {
        await Supabase.instance.client.from('announcements').insert(values);
      }

      if (!mounted) return;

      _clearForm();

      setState(() {
        _announcementsFuture = _loadAnnouncements();
      });
      _scrollToAnnouncements();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            wasEditing
                ? 'Announcement updated.'
                : 'Announcement published successfully.',
          ),
        ),
      );

      // if (!mounted) return;

      // _titleController.clear();
      // _messageController.clear();
      // _locationController.clear();
      // _imageController.clear();

      setState(() {
        _date = null;
        _imageBytes = null;
        _imageName = null;
        _imageMime = null;
        _imageExtension = null;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Announcement published successfully.')),
      );
    } on PostgrestException catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error.message)));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not publish. Please try again.')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  Future<List<Map<String, dynamic>>> _loadAnnouncements() async {
    final rows = await Supabase.instance.client
        .from('announcements')
        .select('*, branches(name)')
        .order('created_at', ascending: false);

    return List<Map<String, dynamic>>.from(rows);
  }

  void _clearForm() {
    _titleController.clear();
    _messageController.clear();
    _locationController.clear();
    _imageController.clear();

    setState(() {
      _editingId = null;
      _existingImagePath = null;
      _branchId = _canPublishChurchWide ? null : _assignedBranchId;
      _date = null;
      _time = const TimeOfDay(hour: 7, minute: 0);
      _imageBytes = null;
      _imageName = null;
      _imageMime = null;
      _imageExtension = null;
    });
  }

  void _editAnnouncement(Map<String, dynamic> announcement) {
    final startsAt = DateTime.parse(
      announcement['starts_at'] as String,
    ).toUtc();

    final imagePath = announcement['image_path'] as String;

    setState(() {
      _editingId = announcement['id'] as String;
      _existingImagePath = imagePath;

      _titleController.text = announcement['title'] as String;
      _messageController.text = announcement['message'] as String;
      _locationController.text = announcement['location'] as String;

      _imageController.text = imagePath.startsWith('https://') ? imagePath : '';

      _branchId = announcement['branch_id'] as String?;
      _date = DateTime(startsAt.year, startsAt.month, startsAt.day);
      _time = TimeOfDay(hour: startsAt.hour, minute: startsAt.minute);

      _imageBytes = null;
      _imageName = null;
      _imageMime = null;
      _imageExtension = null;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;

      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 450),
        curve: Curves.easeInOut,
      );
    });
  }

  Future<void> _deleteAnnouncement(Map<String, dynamic> announcement) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete announcement?'),
        content: Text(
          'Delete "${announcement['title']}"? '
          'It will also be removed from members’ notifications. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    try {
      final deleted = await Supabase.instance.client
          .from('announcements')
          .delete()
          .eq('id', announcement['id'])
          .select('id');

      if (deleted.isEmpty) {
        throw StateError('The announcement could not be deleted.');
      }

      if (!mounted) return;

      if (_editingId == announcement['id']) {
        _clearForm();
      }

      setState(() {
        _announcementsFuture = _loadAnnouncements();
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Announcement deleted.')));
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete the announcement. Please try again.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hour = _time.hour.toString().padLeft(2, '0');
    final minute = _time.minute.toString().padLeft(2, '0');

    return SingleChildScrollView(
      controller: _scrollController,
      padding: const EdgeInsets.all(24),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _editingId == null
                      ? 'Publish an announcement'
                      : 'Edit announcement',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Choose who receives the announcement. '
                  'Members will also receive an in-app notification.',
                  style: TextStyle(color: AppColors.mutedText),
                ),
                const SizedBox(height: 24),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _branchesFuture,
                  builder: (context, snapshot) {
                    if (snapshot.hasError) {
                      return TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _branchesFuture = _loadBranches();
                          });
                        },
                        icon: const Icon(Icons.refresh),
                        label: const Text('Could not load branches. Retry'),
                      );
                    }

                    if (!snapshot.hasData) {
                      return const LinearProgressIndicator();
                    }

                    return DropdownButtonFormField<String>(
                      key: ValueKey('audience-$_editingId'),
                      initialValue: _canPublishChurchWide
                          ? (_branchId ?? 'all')
                          : _assignedBranchId,
                      isExpanded: true,
                      decoration: _decoration('Audience'),
                      items: [
                        if (_canPublishChurchWide)
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('Church-wide — all branches'),
                          ),
                        ...snapshot.data!.map(
                          (branch) => DropdownMenuItem(
                            value: branch['id'] as String,
                            child: Text(branch['name'] as String),
                          ),
                        ),
                      ],
                      onChanged: _saving
                          ? null
                          : (value) {
                              setState(() {
                                _branchId = value == 'all' ? null : value;
                              });
                            },
                    );
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _titleController,
                  decoration: _decoration('Title'),
                  validator: _required,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _messageController,
                  decoration: _decoration('Announcement message'),
                  minLines: 5,
                  maxLines: 10,
                  validator: _required,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _locationController,
                  decoration: _decoration('Location'),
                  validator: _required,
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _imageController,
                  enabled: !_saving && _imageBytes == null,
                  decoration: _decoration('Image URL').copyWith(
                    helperText:
                        'Paste image https link or attach a JPG/PNG below.',
                  ),
                  validator: (value) {
                    if (_imageBytes != null) return null;

                    if ((value?.trim().isEmpty ?? true) &&
                        _existingImagePath != null) {
                      return null;
                    }

                    final uri = Uri.tryParse(value?.trim() ?? '');

                    if (uri == null ||
                        uri.scheme != 'https' ||
                        uri.host.isEmpty) {
                      return 'Enter an HTTPS image URL or attach an image.';
                    }

                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving || _pickingImage ? null : _attachImage,
                      icon: const Icon(Icons.attach_file),
                      label: Text(
                        _pickingImage
                            ? 'Processing Image...'
                            : _imageBytes == null
                            ? 'Attach image'
                            : 'Change image',
                      ),
                    ),
                    if (_imageName != null)
                      Text(
                        _imageName!,
                        style: const TextStyle(color: AppColors.mutedText),
                      ),
                    if (_imageBytes != null)
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () {
                                setState(() {
                                  _imageBytes = null;
                                  _imageName = null;
                                  _imageMime = null;
                                  _imageExtension = null;
                                });
                              },
                        child: const Text('Remove attachment'),
                      ),
                  ],
                ),
                if (_imageBytes != null) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(
                      _imageBytes!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
                ],
                if (_editingId != null &&
                    _existingImagePath != null &&
                    _imageBytes == null) ...[
                  const SizedBox(height: 12),
                  AnnouncementImagePreview(imagePath: _existingImagePath!),
                  const SizedBox(height: 8),
                  const Text(
                    'Above is the uploaded image. Please attach another image or provide a new URL to replace image.',
                    style: TextStyle(fontSize: 12, color: AppColors.mutedText),
                  ),
                ],
                const Padding(
                  padding: EdgeInsets.only(top: 5),
                  child: Text(
                    'The current image will be kept unless you attach a new one.',
                    style: TextStyle(fontSize: 12, color: AppColors.mutedText),
                  ),
                ),
                const SizedBox(height: 20),
                Wrap(
                  spacing: 20,
                  runSpacing: 16,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Tooltip(
                          message: 'Select Date',
                          child: OutlinedButton.icon(
                            onPressed: _saving ? null : _pickDate,
                            icon: const Icon(Icons.calendar_today_outlined),
                            label: Text(
                              _date == null
                                  ? 'Select date'
                                  : '${_date!.day}/${_date!.month}/${_date!.year}',
                            ),
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Select Date',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Tooltip(
                          message: 'Select the starting time',
                          child: OutlinedButton.icon(
                            onPressed: _saving ? null : _pickTime,
                            icon: const Icon(Icons.schedule),
                            label: Text('$hour:$minute GMT'),
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Starting time',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 40),
                SizedBox(
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: _saving || _pickingImage ? null : _publish,
                    icon: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.campaign_outlined),
                    label: Text(
                      _saving
                          ? 'Saving...'
                          : _editingId == null
                          ? 'Publish announcement'
                          : 'Save changes',
                    ),
                  ),
                ),
                if (_editingId != null)
                  TextButton(
                    onPressed: _saving ? null : _clearForm,
                    child: const Text('Cancel editing'),
                  ),
                const SizedBox(height: 36),
                const Divider(),
                const SizedBox(height: 16),
                Row(
                  key: _announcementsKey,
                  children: [
                    const Expanded(
                      child: Text(
                        'Published announcements',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh announcements',
                      onPressed: _saving
                          ? null
                          : () {
                              setState(() {
                                _announcementsFuture = _loadAnnouncements();
                              });
                            },
                      icon: const Icon(Icons.refresh),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                FutureBuilder<List<Map<String, dynamic>>>(
                  future: _announcementsFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState != ConnectionState.done) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (snapshot.hasError) {
                      return const Text(
                        'Could not load announcements. Tap refresh to retry.',
                      );
                    }

                    final announcements = snapshot.data ?? [];

                    if (announcements.isEmpty) {
                      return const Text('No announcements yet.');
                    }

                    return Column(
                      children: announcements.map((announcement) {
                        final branch = announcement['branches'];
                        final audience = branch is Map
                            ? branch['name'] as String? ?? 'Church-wide'
                            : 'Church-wide';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  announcement['title'] as String,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  audience,
                                  style: const TextStyle(
                                    color: AppColors.mutedText,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  children: [
                                    TextButton.icon(
                                      onPressed: _saving || _pickingImage
                                          ? null
                                          : () =>
                                                _editAnnouncement(announcement),
                                      icon: const Icon(Icons.edit_outlined),
                                      label: const Text('Edit'),
                                    ),
                                    TextButton.icon(
                                      onPressed: _saving || _pickingImage
                                          ? null
                                          : () => _deleteAnnouncement(
                                              announcement,
                                            ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: Colors.red,
                                      ),
                                      icon: const Icon(Icons.delete_outline),
                                      label: const Text('Delete'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      }).toList(),
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
