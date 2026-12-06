import 'dart:typed_data';
import 'package:flutter/foundation.dart' show compute;
import 'package:image_picker/image_picker.dart';
import '../../../../core/utils/sermon_image_compressor.dart';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../data/sermons_service.dart';

class AdminSermonsPage extends StatefulWidget {
  const AdminSermonsPage({super.key});
  @override
  State<AdminSermonsPage> createState() => _AdminSermonsPageState();
}

class _AdminSermonsPageState extends State<AdminSermonsPage> {
  final _search = TextEditingController();
  late Future<Map<String, dynamic>> _future;
  int _page = 0;
  String _query = '';
  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _reload() {
    _future = SermonsService.load(
      management: true,
      search: _query,
      offset: _page * 25,
    );
  }

  void _error(Object error) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not complete this action: $error')),
      );
    }
  }

  Future<void> _edit([Map<String, dynamic>? row]) async {
    try {
      final client = Supabase.instance.client;
      final profile = await client
          .from('profiles')
          .select('role,home_branch_id')
          .eq('id', client.auth.currentUser!.id)
          .single();
      final branches = await client
          .from('branches')
          .select('id,name')
          .order('name');
      if (!mounted) return;
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            _SermonDialog(row: row, profile: profile, branches: branches),
      );
      if (saved == true && mounted) setState(_reload);
    } catch (error) {
      _error(error);
    }
  }

  Future<void> _delete(Map<String, dynamic> row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete sermon?'),
        content: Text(
          'Remove “${row['title']}” from the app? The Facebook video will remain on Facebook.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await SermonsService.delete(row['id'] as String);
      if (mounted) setState(_reload);
    } catch (error) {
      _error(error);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(24),
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 16,
        runSpacing: 16,
        children: [
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Sermons',
                style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 8),
              Text('Publish Facebook sermons and services for your members.'),
            ],
          ),
          FilledButton.icon(
            onPressed: () => _edit(),
            icon: const Icon(Icons.add),
            label: const Text('Add sermon'),
          ),
        ],
      ),
      const SizedBox(height: 24),
      TextField(
        controller: _search,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => setState(() {
          _query = _search.text.trim();
          _page = 0;
          _reload();
        }),
        decoration: InputDecoration(
          labelText: 'Search sermons',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: IconButton(
            onPressed: () => setState(() {
              _query = _search.text.trim();
              _page = 0;
              _reload();
            }),
            icon: const Icon(Icons.search),
          ),
        ),
      ),
      const SizedBox(height: 24),
      FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return Center(
              child: snapshot.hasError
                  ? TextButton(
                      onPressed: () => setState(_reload),
                      child: const Text('Could not load sermons. Retry'),
                    )
                  : const CircularProgressIndicator(),
            );
          }
          final rows = List<Map<String, dynamic>>.from(
            snapshot.data!['rows'] as List,
          );
          final total = (snapshot.data!['total'] as num).toInt();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (rows.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text(
                    'No sermons found. Add a Facebook link to get started.',
                  ),
                ),
              for (final row in rows)
                Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          row['title'] as String,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${row['branch_name'] ?? 'Church-wide'} · ${row['sermon_date']} · ${row['published'] == true ? 'Published' : 'Draft'}',
                        ),
                        const SizedBox(height: 8),
                        Text(row['facebook_url'] as String),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          children: [
                            TextButton.icon(
                              onPressed: () => _edit(row),
                              icon: const Icon(Icons.edit_outlined),
                              label: const Text('Edit'),
                            ),
                            TextButton.icon(
                              onPressed: () => _delete(row),
                              icon: const Icon(Icons.delete_outline),
                              label: const Text('Delete'),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    onPressed: _page == 0
                        ? null
                        : () => setState(() {
                            _page--;
                            _reload();
                          }),
                    icon: const Icon(Icons.chevron_left),
                  ),
                  Text('Page ${_page + 1}'),
                  IconButton(
                    onPressed: (_page + 1) * 25 >= total
                        ? null
                        : () => setState(() {
                            _page++;
                            _reload();
                          }),
                    icon: const Icon(Icons.chevron_right),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    ],
  );
}

class _SermonDialog extends StatefulWidget {
  const _SermonDialog({
    this.row,
    required this.profile,
    required this.branches,
  });
  final Map<String, dynamic>? row;
  final Map<String, dynamic> profile;
  final List<Map<String, dynamic>> branches;
  @override
  State<_SermonDialog> createState() => _SermonDialogState();
}

class _SermonDialogState extends State<_SermonDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _title, _description, _link, _thumbnail;
  late String _branch;
  late DateTime _date;
  late bool _published;
  bool _saving = false;
  bool _picking = false;
  Uint8List? _imageBytes;
  String? _uploadedReference;
  String? _uploadedBranch;
  String? _error;
  bool get _super => widget.profile['role'] == 'super_admin';
  @override
  void initState() {
    super.initState();
    final r = widget.row;
    _title = TextEditingController(text: r?['title']);
    _description = TextEditingController(text: r?['description']);
    _link = TextEditingController(text: r?['facebook_url']);
    _thumbnail = TextEditingController(text: r?['thumbnail_url']);
    _branch =
        (r == null ? widget.profile['home_branch_id'] : r['branch_id'])
            as String? ??
        '';
    _date =
        DateTime.tryParse(r?['sermon_date'] as String? ?? '') ?? DateTime.now();
    _published = r?['published'] as bool? ?? true;
  }

  @override
  void dispose() {
    for (final c in [_title, _description, _link, _thumbnail]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _attach() async {
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final file = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (file == null) return;
      if (await file.length() > maxSermonSourceBytes) {
        throw StateError('Choose an original image no larger than 5 MB.');
      }
      final bytes = await compute(
        compressSermonImage,
        await file.readAsBytes(),
      );
      if (mounted) {
        setState(() {
          _imageBytes = bytes;
          _uploadedReference = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      var imagePath = _thumbnail.text.trim();
      if (_imageBytes != null) {
        if (_uploadedReference == null || _uploadedBranch != _branch) {
          _uploadedReference = await SermonsService.uploadThumbnail(
            _imageBytes!,
            _branch.isEmpty ? null : _branch,
          );
          _uploadedBranch = _branch;
        }
        imagePath = _uploadedReference!;
      }
      await SermonsService.save({
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'facebook_url': _link.text.trim(),
        'thumbnail_url': imagePath,
        'branch_id': _branch.isEmpty ? null : _branch,
        'sermon_date':
            '${_date.year.toString().padLeft(4, '0')}-${_date.month.toString().padLeft(2, '0')}-${_date.day.toString().padLeft(2, '0')}',
        'published': _published,
      }, widget.row?['id'] as String?);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.toString();
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.row == null ? 'Add sermon' : 'Edit sermon'),
    content: SizedBox(
      width: 560,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _branch,
                decoration: const InputDecoration(labelText: 'Audience'),
                items: [
                  if (!_super && _branch.isEmpty)
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Branch required — contact an administrator'),
                    ),
                  if (_super)
                    const DropdownMenuItem(
                      value: '',
                      child: Text('Church-wide — all branches'),
                    ),
                  for (final b in widget.branches)
                    if (_super || b['id'] == widget.profile['home_branch_id'])
                      DropdownMenuItem(
                        value: b['id'] as String,
                        child: Text(b['name'] as String),
                      ),
                ],
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _branch = value ?? ''),
                validator: (value) =>
                    !_super && (value == null || value.isEmpty)
                    ? 'Select your branch.'
                    : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _title,
                enabled: !_saving,
                maxLength: 200,
                decoration: const InputDecoration(labelText: 'Title'),
                validator: (value) => value == null || value.trim().isEmpty
                    ? 'Enter a title.'
                    : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _description,
                enabled: !_saving,
                maxLines: 3,
                maxLength: 4000,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _link,
                enabled: !_saving,
                decoration: const InputDecoration(
                  labelText: 'Facebook video / service URL',
                ),
                validator: (value) => SermonsService.validFacebook(value ?? '')
                    ? null
                    : 'Enter an HTTPS Facebook or fb.watch link.',
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _saving || _picking ? null : _attach,
                icon: const Icon(Icons.attach_file),
                label: Text(_picking ? 'Preparing image…' : 'Attach thumbnail'),
              ),
              const SizedBox(height: 8),
              const Text(
                'Maximum 100 KB. Larger images are compressed automatically.',
                style: TextStyle(fontSize: 12),
              ),
              if (_imageBytes != null) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.memory(
                    _imageBytes!,
                    height: 150,
                    fit: BoxFit.cover,
                  ),
                ),
                Text(
                  '${(_imageBytes!.length / 1000).toStringAsFixed(1)} KB',
                  style: const TextStyle(fontSize: 12),
                ),
              ] else if (_thumbnail.text.isNotEmpty) ...[
                const SizedBox(height: 12),
                if ((widget.row?['thumbnail_display_url'] as String? ?? '')
                    .isNotEmpty)
                  Image.network(
                    widget.row!['thumbnail_display_url'] as String,
                    height: 150,
                    fit: BoxFit.cover,
                    errorBuilder: (_, error, stack) => const Text(
                      'Preview unavailable. Existing thumbnail will be kept.',
                    ),
                  ),
                const Text(
                  'The current thumbnail will be kept unless you attach a replacement.',
                  style: TextStyle(fontSize: 12),
                ),
              ],
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _saving
                    ? null
                    : () async {
                        final date = await showDatePicker(
                          context: context,
                          initialDate: _date,
                          firstDate: DateTime(2000),
                          lastDate: DateTime(2100),
                        );
                        if (date != null && mounted) {
                          setState(() => _date = date);
                        }
                      },
                icon: const Icon(Icons.calendar_today_outlined),
                label: Text(
                  'Sermon date: ${_date.day}/${_date.month}/${_date.year}',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Published'),
                subtitle: const Text('Visible to members when enabled'),
                value: _published,
                onChanged: _saving
                    ? null
                    : (value) => setState(() => _published = value),
              ),
              if (_error != null)
                Text(_error!, style: const TextStyle(color: Colors.red)),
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
      FilledButton(
        onPressed: _saving || _picking ? null : _save,
        child: Text(_saving ? 'Saving…' : 'Save sermon'),
      ),
    ],
  );
}
