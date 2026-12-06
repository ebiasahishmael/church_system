import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../features/teachings/data/sermons_service.dart';

class SermonCard extends StatelessWidget {
  const SermonCard({super.key, required this.sermon});
  final Map<String, dynamic> sermon;
  Future<void> _open(BuildContext context) async {
    try {
      final link = sermon['facebook_url'] as String;
      if (!SermonsService.validFacebook(link) ||
          !await launchUrl(
            Uri.parse(link),
            mode: LaunchMode.externalApplication,
          )) {
        throw StateError('Unavailable');
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open this Facebook link.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final image = sermon['thumbnail_display_url'] as String? ?? '';
    return Material(
      color: const Color(0xFF1198CC),
      borderRadius: BorderRadius.circular(24),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (image.isNotEmpty)
              Image.network(
                image,
                fit: BoxFit.cover,
                errorBuilder: (_, error, stack) => const Center(
                  child: Icon(
                    Icons.church_outlined,
                    color: Colors.white24,
                    size: 70,
                  ),
                ),
              ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xDD000000)],
                ),
              ),
            ),
            const Positioned(
              top: 12,
              right: 12,
              child: Icon(
                Icons.play_circle_outline,
                color: Colors.white,
                size: 34,
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sermon['title'] as String,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    sermon['description'] as String? ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
