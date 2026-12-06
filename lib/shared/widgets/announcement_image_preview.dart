import 'package:flutter/material.dart';

import '../../core/services/r2_media_service.dart';
import '../../core/theme/app_colors.dart';

class AnnouncementImagePreview extends StatefulWidget {
  const AnnouncementImagePreview({
    super.key,
    required this.imagePath,
    this.height = 180,
  });

  final String imagePath;
  final double height;

  @override
  State<AnnouncementImagePreview> createState() =>
      _AnnouncementImagePreviewState();
}

class _AnnouncementImagePreviewState extends State<AnnouncementImagePreview> {
  late Future<String> _future;

  @override
  void initState() {
    super.initState();
    _future = R2MediaService.resolveImagePath(widget.imagePath);
  }

  @override
  void didUpdateWidget(covariant AnnouncementImagePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imagePath != widget.imagePath) {
      _future = R2MediaService.resolveImagePath(widget.imagePath);
    }
  }

  void _retry() {
    setState(() {
      _future = R2MediaService.resolveImagePath(widget.imagePath);
    });
  }

  Widget _unavailable() {
    return Container(
      height: widget.height,
      width: double.infinity,
      color: const Color(0xFFEAF6FB),
      child: Center(
        child: TextButton.icon(
          onPressed: _retry,
          icon: const Icon(Icons.refresh),
          label: const Text('Image unavailable. Retry'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: FutureBuilder<String>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return SizedBox(
              height: widget.height,
              child: const Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError ||
              !snapshot.hasData ||
              snapshot.data!.isEmpty) {
            return _unavailable();
          }
          final path = snapshot.data!;
          final ImageProvider image = path.startsWith('https://')
              ? NetworkImage(path)
              : AssetImage(path);
          return Image(
            image: image,
            height: widget.height,
            width: double.infinity,
            fit: BoxFit.contain,
            errorBuilder: (_, error, stackTrace) => _unavailable(),
            loadingBuilder: (context, child, progress) {
              if (progress == null) return child;
              return SizedBox(
                height: widget.height,
                child: const Center(
                  child: CircularProgressIndicator(
                    color: AppColors.primaryBlue,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
