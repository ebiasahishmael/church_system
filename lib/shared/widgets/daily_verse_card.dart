import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services/daily_verse_service.dart';
import '../../core/theme/app_colors.dart';
import '../models/bible_verse.dart';

class DailyVerseCard extends StatefulWidget {
  const DailyVerseCard({super.key});

  @override
  State<DailyVerseCard> createState() => _DailyVerseCardState();
}

class _DailyVerseCardState extends State<DailyVerseCard> {
  late final Future<BibleVerse> _verseFuture;

  @override
  void initState() {
    super.initState();
    _verseFuture = DailyVerseService().fetchTodayVerse();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BibleVerse>(
      future: _verseFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _VerseMessageCard(
            message:
                'Today’s verse could not be loaded. Please try again later.',
          );
        }

        if (!snapshot.hasData) {
          return const _VerseMessageCard(message: 'Loading today’s verse...');
        }

        final verse = snapshot.data!;

        return ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Container(
            height: 180,
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('assets/images/verse_background.jpg'),
                fit: BoxFit.cover,
              ),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: Container(color: Colors.white.withValues(alpha: 0.10)),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Verse',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Expanded(
                        child: SizedBox(
                          width: double.infinity,
                          child: Text(
                            verse.text,
                            maxLines: 4,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      //const SizedBox(height: 3),
                      Text(
                        verse.reference,
                        style: const TextStyle(
                          color: AppColors.accentYellow,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          _VerseAction(
                            icon: Icons.copy_outlined,
                            label: 'Copy',
                            onTap: () async {
                              await Clipboard.setData(
                                ClipboardData(text: verse.shareText),
                              );

                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Verse copied.'),
                                  ),
                                );
                              }
                            },
                          ),
                          _VerseAction(
                            icon: Icons.ios_share_outlined,
                            label: 'Share',
                            onTap: () {
                              SharePlus.instance.share(
                                ShareParams(text: verse.shareText),
                              );
                            },
                          ),
                          _VerseAction(
                            icon: Icons.menu_book_outlined,
                            label: 'Read',
                            onTap: () => _showVerseReader(context, verse),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showVerseReader(BuildContext context, BibleVerse verse) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                verse.reference,
                style: const TextStyle(
                  color: AppColors.primaryBlue,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                verse.text,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.darkText,
                  fontSize: 17,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'World English Bible (WEB)',
                style: TextStyle(color: AppColors.mutedText, fontSize: 12),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _VerseAction extends StatelessWidget {
  const _VerseAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(9),
      onTap: onTap,
      child: Container(
        width: 82,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.22),
          borderRadius: BorderRadius.circular(9),
          border: Border.all(color: Colors.white.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: Colors.white),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VerseMessageCard extends StatelessWidget {
  const _VerseMessageCard({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 195,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primaryBlue.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(22),
      ),
      alignment: Alignment.center,
      child: Text(
        message,
        textAlign: TextAlign.center,
        style: const TextStyle(color: AppColors.darkText),
      ),
    );
  }
}
