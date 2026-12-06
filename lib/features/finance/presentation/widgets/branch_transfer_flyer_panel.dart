import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/services/r2_media_service.dart';
import '../../../../core/services/transfer_flyer_service.dart';
import '../../../../core/theme/app_colors.dart';

class BranchTransferFlyerPanel extends StatefulWidget {
  const BranchTransferFlyerPanel({super.key, required this.branches});
  final List<Map<String, dynamic>> branches;
  @override
  State<BranchTransferFlyerPanel> createState() =>
      _BranchTransferFlyerPanelState();
}

class _BranchTransferFlyerPanelState extends State<BranchTransferFlyerPanel> {
  String? _branch, _reference, _url, _error;
  bool _loading = false, _saving = false;
  int _request = 0;

  @override
  void initState() {
    super.initState();
    if (widget.branches.length == 1) {
      _branch = widget.branches.first['id'] as String;
      _load();
    }
  }

  Future<void> _load() async {
    final branch = _branch;
    final request = ++_request;
    if (branch == null) return;
    setState(() {
      _loading = true;
      _url = null;
      _reference = null;
      _error = null;
    });
    try {
      final reference = await TransferFlyerService.loadReference(
        branchId: branch,
      );
      if (!mounted || request != _request) return;
      setState(() => _reference = reference);
      final url = reference == null
          ? null
          : await R2MediaService.resolveImagePath(reference);
      if (!mounted || request != _request) return;
      setState(() {
        _url = url;
        _loading = false;
      });
    } catch (_) {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = 'Could not load the branch flyer. Try again.';
        });
      }
    }
  }

  Future<void> _upload() async {
    final branch = _branch;
    if (branch == null || _loading || _saving || _error != null) return;
    setState(() => _saving = true);
    try {
      final image = await ImagePicker().pickImage(source: ImageSource.gallery);
      if (image == null || !mounted) return;
      if (await image.length() > 5 * 1024 * 1024) {
        throw StateError('Choose an original image no larger than 5 MB.');
      }
      final source = await image.readAsBytes();
      final reference = await TransferFlyerService.upload(source, branch);
      await TransferFlyerService.save(branch, reference, _reference);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Branch transfer flyer saved.')),
      );
      await _load();
    } catch (error) {
      if (!mounted) return;
      final message = error is PostgrestException
          ? error.message
          : error is StateError
          ? error.message.toString()
          : 'Could not save the flyer. Reload it and try again.';
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
      await _load();
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _remove() async {
    final branch = _branch;
    if (branch == null || _reference == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove transfer flyer?'),
        content: const Text(
          'The payment account details will remain available to members.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove flyer'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    try {
      await TransferFlyerService.save(branch, null, _reference);
      if (!mounted) return;
      await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not remove the flyer. Reload and try again.'),
          ),
        );
        await _load();
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = _loading || _saving;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFE4EDF2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Branch transfer flyer',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          const Text(
            'Upload one flyer per branch for the mobile Transfer tab. Larger images are compressed to a maximum of 150 KB. Payment details below remain separate.',
            style: TextStyle(color: AppColors.mutedText, height: 1.5),
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _branch,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Flyer branch',
              border: OutlineInputBorder(),
            ),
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
            onChanged: busy
                ? null
                : (value) {
                    _branch = value;
                    _load();
                  },
          ),
          const SizedBox(height: 16),
          if (busy) const LinearProgressIndicator(),
          if (_url != null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Image.network(
                _url!,
                height: 240,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const Text(
                  'Image preview unavailable. Reload to try again.',
                ),
              ),
            ),
          if (_branch == null)
            const Text('Select a branch to manage its flyer.'),
          if (!busy && _branch != null && _reference == null && _error == null)
            const Text('No transfer flyer has been uploaded for this branch.'),
          if (_error != null)
            Text(_error!, style: const TextStyle(color: Colors.red)),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: busy || _branch == null || _error != null
                    ? null
                    : _upload,
                icon: const Icon(Icons.upload_outlined),
                label: Text(
                  _reference == null ? 'Upload flyer' : 'Replace flyer',
                ),
              ),
              if (_reference != null)
                OutlinedButton.icon(
                  onPressed: busy ? null : _remove,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove flyer'),
                ),
              if (_branch != null)
                TextButton(
                  onPressed: busy ? null : _load,
                  child: const Text('Reload flyer'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
