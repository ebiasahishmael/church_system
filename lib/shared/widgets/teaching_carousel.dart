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
    return InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => _openFacebook(context),
      child: Ink(
        width: 190,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          image: DecorationImage(
            image: AssetImage(teaching.thumbnailAsset),
            fit: BoxFit.cover,
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  gradient: LinearGradient(
                    colors: [
                      Colors.black.withValues(alpha: 0.08),
                      Colors.black.withValues(alpha: 0.78),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
            ),
            // Positioned(
            //   right: -18,
            //   top: -18,
            //   child: Icon(
            //     teaching.icon,
            //     size: 108,
            //     color: Colors.white.withValues(alpha: 0.14),
            //   ),
            // ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    teaching.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    teaching.subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.84),
                      fontSize: 12,
                    ),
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
