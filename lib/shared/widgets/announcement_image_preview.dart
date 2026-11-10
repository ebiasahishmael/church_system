import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/theme/app_colors.dart';

class AnnouncementImagePreview extends StatefulWidget {
  const AnnouncementImagePreview({super.key, required this.imagePath});

  final String imagePath;

  @override
  State<AnnouncementImagePreview> createState() =>
      _AnnouncementImagePreviewState();
}

class _AnnouncementImagePreviewState extends State<AnnouncementImagePreview> {
  late Future<String> _imageFuture;

  @override
  void initState() {
    super.initState();
    _imageFuture = _resolveImage();
  }

  @override
  void didUpdateWidget(covariant AnnouncementImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.imagePath != widget.imagePath) {
      _imageFuture = _resolveImage();
    }
  }

  Future<String> _resolveImage() async {
    if (!widget.imagePath.startsWith('storage:')) {
      return widget.imagePath;
    }

    return Supabase.instance.client.storage
        .from('announcement-images')
        .createSignedUrl(widget.imagePath.substring('storage:'.length), 3600);
  }

  Widget _unavailable() {
    return Container(
      height: 180,
      alignment: Alignment.center,
      color: const Color(0xFFE4F4FB),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.image_not_supported_outlined,
            color: AppColors.primaryBlue,
            size: 36,
          ),
          SizedBox(height: 8),
          Text('Image preview unavailable'),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: FutureBuilder<String>(
        future: _imageFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator()),
            );
          }

          if (snapshot.hasError || snapshot.data == null) {
            return _unavailable();
          }

          final path = snapshot.data!;
          final ImageProvider image = path.startsWith('https://')
              ? NetworkImage(path)
              : AssetImage(path);

          return Image(
            image: image,
            height: 180,
            width: double.infinity,
            fit: BoxFit.cover,
            errorBuilder: (_, error, stackTrace) => _unavailable(),
          );
        },
      ),
    );
  }
}
