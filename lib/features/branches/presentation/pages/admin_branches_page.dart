import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/dashbooard_auto_refresh.dart';
import 'edit_branch_dialog.dart';
import 'create_branch_dialog.dart';

class AdminBranchesPage extends StatefulWidget {
  const AdminBranchesPage({super.key});

  @override
  State<AdminBranchesPage> createState() => _AdminBranchesPageState();
}

class _AdminBranchesPageState extends State<AdminBranchesPage> {
  //late Future<List<Map<String, dynamic>>> _future;
  bool _exporting = false;
  bool _deletingBranch = false;
  int _branchRevision = 0;

  // @override
  // void initState() {
  //   super.initState();
  //   _future = _load();
  // }

  Future<List<Map<String, dynamic>>> _load() async {
    final client = Supabase.instance.client;
    final user = client.auth.currentUser;

    if (user == null) {
      throw StateError('Please sign in again.');
    }

    final profile = await client
        .from('profiles')
        .select('role')
        .eq('id', user.id)
        .single();

    if (profile['role'] != 'super_admin') {
      throw StateError('Branch management requires super admin access.');
    }

    final rows = await client
        .from('branches')
        .select('id, name, code, city')
        .order('name');

    return List<Map<String, dynamic>>.from(rows);
  }

  // void _refresh() {
  //   setState(() {
  //     _future = _load();
  //   });
  // }

  Future<void> _createBranch() async {
    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const CreateBranchDialog(),
    );

    if (saved != true || !mounted) return;
    setState(() {
      _branchRevision++;
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Branch created.')));
  }

  Future<void> _deleteBranch(Map<String, dynamic> branch) async {
    if (_deletingBranch) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete branch?'),
        content: Text(
          'Delete "${branch['name']}"? This cannot be undone. '
          'Only an unused branch can be deleted. '
          'Its printed attendance QR code will stop working.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Delete branch'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted || _deletingBranch) return;
    setState(() => _deletingBranch = true);

    try {
      await Supabase.instance.client.rpc(
        'delete_unused_branch',
        params: {'p_branch_id': branch['id']},
      );

      if (!mounted) return;
      setState(() => _branchRevision++);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Branch deleted.')));
    } on PostgrestException catch (error) {
      if (!mounted) return;
      final message = error.code == '23503'
          ? 'This branch has linked records and cannot be deleted.'
          : error.message;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not delete the branch. Please try again.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _deletingBranch = false);
    }
  }

  String _payload(Map<String, dynamic> branch) {
    final code = (branch['code'] as String).trim().toLowerCase();
    return 'mmc://attendance/$code';
  }

  void _paintText(Canvas canvas, String text, double top, double fontSize) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: Colors.black,
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
        ),
      ),
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
      maxLines: 2,
    );

    painter.layout(maxWidth: 1000);
    painter.paint(canvas, Offset((1200 - painter.width) / 2, top));
    painter.dispose();
  }

  Future<void> _saveQr(
    Map<String, dynamic> branch,
    BuildContext buttonContext,
  ) async {
    if (_exporting) return;
    _exporting = true;

    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;

    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);

      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 1200, 1400),
        Paint()..color = Colors.white,
      );

      _paintText(canvas, 'Miracle Manna Church', 55, 44);
      _paintText(canvas, branch['name'] as String, 130, 36);

      canvas.save();
      canvas.translate(150, 250);

      QrPainter(
        data: _payload(branch),
        version: QrVersions.auto,
        errorCorrectionLevel: QrErrorCorrectLevel.M,
        gapless: true,
      ).paint(canvas, const Size(900, 900));

      canvas.restore();

      _paintText(canvas, 'Scan in the church app to check in', 1210, 30);
      // _paintText(canvas, 'Keep this QR code for future services', 1270, 25);

      final picture = recorder.endRecording();
      final image = await picture.toImage(1200, 1400);
      picture.dispose();

      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();

      if (data == null) {
        throw StateError('Could not create the QR image.');
      }

      if (!mounted) return;

      final code = (branch['code'] as String).trim().toLowerCase();

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
              mimeType: 'image/png',
            ),
          ],
          fileNameOverrides: ['miracle-manna-$code-attendance.png'],
          sharePositionOrigin: origin,
          downloadFallbackEnabled: true,
        ),
      );
    } catch (_) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save the QR image. Please try again.'),
        ),
      );
    } finally {
      _exporting = false;
    }
  }

  void _showQr(Map<String, dynamic> branch) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Text('${branch['name']} attendance'),
          content: SizedBox(
            width: 340,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  QrImageView(
                    data: _payload(branch),
                    version: QrVersions.auto,
                    errorCorrectionLevel: QrErrorCorrectLevel.M,
                    backgroundColor: Colors.white,
                    padding: const EdgeInsets.all(24),
                    semanticsLabel: 'Attendance QR code for ${branch['name']}',
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Print once and reuse for future services.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.mutedText, height: 1.5),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Close'),
            ),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: _payload(branch)));

                if (!dialogContext.mounted) return;

                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('QR text copied.')),
                );
              },
              child: const Text('Copy QR text'),
            ),
            Builder(
              builder: (buttonContext) {
                return FilledButton.icon(
                  onPressed: () => _saveQr(branch, buttonContext),
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: const Text('Save / share QR'),
                );
              },
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final padding = constraints.maxWidth < 600 ? 20.0 : 28.0;

        return ListView(
          padding: EdgeInsets.all(padding),
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Church branches',
                    style: TextStyle(
                      color: AppColors.darkText,
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _createBranch,
                  icon: const Icon(Icons.add, size: 19),
                  label: const Text('Add branch'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'View branch details and save permanent attendance QR codes.',
              style: TextStyle(color: AppColors.mutedText, height: 1.5),
            ),
            const SizedBox(height: 24),
            DashboardAutoRefresh<List<Map<String, dynamic>>>(
              key: ValueKey(_branchRevision),
              load: _load,
              builder: (context, snapshot) {
                if (snapshot.connectionState != ConnectionState.done) {
                  return const Padding(
                    padding: EdgeInsets.all(40),
                    child: Center(child: CircularProgressIndicator()),
                  );
                }

                if (snapshot.hasError) {
                  return const Text(
                    'Could not load branches. Retrying automatically.',
                    style: TextStyle(color: AppColors.mutedText),
                  );
                }

                final branches = snapshot.data ?? [];

                if (branches.isEmpty) {
                  return const Text('No branches added yet.');
                }

                return Column(
                  children: branches.map((branch) {
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: const Color(0xFFE4EDF2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const CircleAvatar(
                                backgroundColor: Color(0xFFEAF6FB),
                                child: Icon(
                                  Icons.church_outlined,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      branch['name'] as String,
                                      style: const TextStyle(
                                        color: AppColors.darkText,
                                        fontSize: 17,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 5),
                                    Text(
                                      branch['city'] as String? ??
                                          'City not added',
                                      style: const TextStyle(
                                        color: AppColors.mutedText,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 16,
                            runSpacing: 12,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                'Branch code: ${branch['code']}',
                                style: const TextStyle(
                                  color: AppColors.mutedText,
                                  fontSize: 12,
                                ),
                              ),
                              OutlinedButton.icon(
                                onPressed: () => _showQr(branch),
                                icon: const Icon(Icons.qr_code_2, size: 19),
                                label: const Text('Attendance QR'),
                              ),
                              TextButton.icon(
                                onPressed: () async {
                                  final saved = await showDialog<bool>(
                                    context: context,
                                    barrierDismissible: false,
                                    builder: (_) =>
                                        EditBranchDialog(branch: branch),
                                  );

                                  if (saved != true ||
                                      !mounted ||
                                      !context.mounted) {
                                    return;
                                  }

                                  setState(() {
                                    _branchRevision++;
                                  });

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Branch updated.'),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.edit_outlined, size: 18),
                                label: const Text('Edit branch'),
                              ),
                              TextButton.icon(
                                onPressed: _deletingBranch
                                    ? null
                                    : () => _deleteBranch(branch),
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.red,
                                ),
                                icon: const Icon(
                                  Icons.delete_outline,
                                  size: 18,
                                ),
                                label: const Text('Delete branch'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
