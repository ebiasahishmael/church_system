import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

class TeachingCarousel extends StatelessWidget {
  const TeachingCarousel({super.key});

  static const _teachings = [
    _TeachingPreview(
      title: 'Happy New Month Family!',
      subtitle: 'Powerful Declarations by Pastor Obed over your life!',
      icon: Icons.church_outlined,
      facebookUrl: 'https://www.facebook.com/reel/28467785592915414',
      thumbnailAsset: 'assets/images/decree.jpg',
    ),
    _TeachingPreview(
      title: 'YEAST SUNDAY',
      subtitle: 'JOINT SERVICE || DR RICHARD OBENG || 27TH SEPTEMBER, 2026',
      icon: Icons.menu_book_outlined,
      facebookUrl: 'https://www.facebook.com/MMC1245/videos/2135938560694793',
      thumbnailAsset: 'assets/images/yeast_sunday.jpg',
    ),
    _TeachingPreview(
      title: 'TRUTH EXPERIENCE',
      subtitle:
          '1ST SERVICE || Ps. OBED JOY OBENG(DA BISHOP) || 20th September,2026',
      icon: Icons.volunteer_activism_outlined,
      facebookUrl: 'https://www.facebook.com/MMC1245/videos/931567462904740',
      thumbnailAsset: 'assets/images/truth_experience.jpg',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 184,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _teachings.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          return _TeachingCard(teaching: _teachings[index]);
        },
      ),
    );
  }
}

class _TeachingCard extends StatelessWidget {
  const _TeachingCard({required this.teaching});

  final _TeachingPreview teaching;

  Future<void> _openFacebook(BuildContext context) async {
    final facebookUrl = Uri.tryParse(teaching.facebookUrl);

    if (facebookUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This teaching link has not been added yet.'),
        ),
      );
      return;
    }

    final opened = await launchUrl(
      facebookUrl,
      mode: LaunchMode.externalApplication,
    );

    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the Facebook page.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 260,
      child: Material(
        color: const Color(0xFF153343),
        borderRadius: BorderRadius.circular(22),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              teaching.thumbnailAsset,
              fit: BoxFit.cover,
              errorBuilder: (_, error, stackTrace) {
                return const Center(
                  child: Icon(
                    Icons.image_not_supported_outlined,
                    color: Colors.white54,
                    size: 32,
                  ),
                );
              },
            ),

            // Keep the image visible while making the text readable.
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withValues(alpha: 0.05),
                    Colors.black.withValues(alpha: 0.20),
                    Colors.black.withValues(alpha: 0.85),
                  ],
                  stops: const [0, 0.35, 1],
                ),
              ),
            ),

            Positioned(
              top: 14,
              right: 14,
              child: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.24),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.45),
                  ),
                ),
                child: const Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    teaching.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      height: 1.2,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.25,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    teaching.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.80),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),

            Positioned.fill(
              child: Material(
                color: Colors.transparent,
                child: InkWell(onTap: () => _openFacebook(context)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TeachingPreview {
  const _TeachingPreview({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.facebookUrl,
    required this.thumbnailAsset,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String facebookUrl;
  final String thumbnailAsset;
}
