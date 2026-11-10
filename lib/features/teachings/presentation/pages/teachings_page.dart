import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../shared/widgets/member_search.dart';
import '../../../../core/theme/app_colors.dart';

class TeachingsPage extends StatelessWidget {
  const TeachingsPage({super.key});

  static const _teachings = [
    _TeachingItem(
      title: 'Happy New Month Family!',
      subtitle: 'Powerful declarations by Pastor Theodore',
      imagePath: 'assets/images/decree.jpg',
      facebookUrl: 'https://www.facebook.com/reel/28467785592915414',
    ),
    _TeachingItem(
      title: 'YEAST SUNDAY',
      subtitle: 'Join service with Dr Richard Owusu',
      imagePath: 'assets/images/yeast_sunday.jpg',
      facebookUrl: 'https://www.facebook.com/MMC1245/videos/2135938560694793',
    ),
    _TeachingItem(
      title: 'Truth Experience',
      subtitle: '1st service with Ps. Obed Joy Obeng (Da Bishop)',
      imagePath: 'assets/images/truth_experience.jpg',
      facebookUrl: 'https://www.facebook.com/MMC1245/videos/931567462904740',
    ),
  ];

  Future<void> _openVideo(BuildContext context, String facebookUrl) async {
    final url = Uri.tryParse(facebookUrl);

    if (url == null || facebookUrl.startsWith('PASTE_')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('The Facebook video link has not been added yet.'),
        ),
      );
      return;
    }

    final opened = await launchUrl(url, mode: LaunchMode.externalApplication);

    if (!opened && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open this Facebook video.')),
      );
    }
  }

  Future<void> _openSearch(BuildContext context) async {
    await showMemberSearch(
      context,
      hint: 'Search teachings',
      loadItems: () async {
        return _teachings.map((teaching) {
          return MemberSearchItem(
            title: teaching.title,
            subtitle: teaching.subtitle,
            keywords: '',
            onSelected: () {
              _openVideo(context, teaching.facebookUrl);
            },
          );
        }).toList();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Teachings & Preachings',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        backgroundColor: const Color(0xFFEAF6FB),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          IconButton(
            tooltip: 'Search teachings',
            onPressed: () => _openSearch(context),
            icon: const Icon(Icons.search_rounded),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: GridView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _teachings.length,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
          crossAxisSpacing: 14,
          mainAxisSpacing: 14,
          childAspectRatio: 0.82,
        ),
        itemBuilder: (context, index) {
          final teaching = _teachings[index];

          return InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => _openVideo(context, teaching.facebookUrl),
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                image: DecorationImage(
                  image: AssetImage(teaching.imagePath),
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
                            Colors.black.withValues(alpha: 0.06),
                            Colors.black.withValues(alpha: 0.82),
                          ],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: AppColors.primaryBlue,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.play_arrow_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          teaching.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          teaching.subtitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.85),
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
        },
      ),
    );
  }
}

class _TeachingItem {
  const _TeachingItem({
    required this.title,
    required this.subtitle,
    required this.imagePath,
    required this.facebookUrl,
  });

  final String title;
  final String subtitle;
  final String imagePath;
  final String facebookUrl;
}
