import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/services/daily_verse_service.dart';
import '../../core/theme/app_colors.dart';
import '../models/bible_verse.dart';
import 'dart:async';

class DailyVerseCard extends StatefulWidget {
  const DailyVerseCard({super.key});

  @override
  State<DailyVerseCard> createState() => _DailyVerseCardState();
}

class _DailyVerseCardState extends State<DailyVerseCard>
    with WidgetsBindingObserver {
  late Future<BibleVerse> _verseFuture;
  late String _backgroundAsset;
  late String _currentDay;

  Timer? _midnightTimer;

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);
    _loadToday();
    _scheduleMidnightRefresh();
  }

  void _loadToday() {
    final now = DateTime.now().toUtc();
    final day = DateTime.utc(now.year, now.month, now.day);

    _currentDay = day.toIso8601String();

    final dayNumber = day.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
    final imageNumber = (dayNumber % 8) + 1;

    _backgroundAsset =
        'assets/images/verse_backgrounds/'
        'verse_background_$imageNumber.jpg';

    _verseFuture = DailyVerseService().fetchTodayVerse();
  }

  void _checkDay() {
    final now = DateTime.now().toUtc();
    final day = DateTime.utc(now.year, now.month, now.day);

    if (day.toIso8601String() != _currentDay) {
      setState(() {
        _loadToday();
      });
    }
  }

  void _scheduleMidnightRefresh() {
    _midnightTimer?.cancel();

    final now = DateTime.now().toUtc();
    final nextMidnight = DateTime.utc(now.year, now.month, now.day + 1);

    _midnightTimer = Timer(
      nextMidnight.difference(now) + const Duration(seconds: 1),
      () {
        if (!mounted) return;

        _checkDay();
        _scheduleMidnightRefresh();
      },
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkDay();
      _scheduleMidnightRefresh();
    } else {
      _midnightTimer?.cancel();
    }
  }

  @override
  void dispose() {
    _midnightTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<BibleVerse>(
      future: _verseFuture,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return InkWell(
            onTap: () {
              setState(() {
                _verseFuture = DailyVerseService().fetchTodayVerse();
              });
            },
            child: const _VerseMessageCard(
              message: 'Could not load today’s verse. Tap to retry.',
            ),
          );
        }

        if (!snapshot.hasData) {
          return const _VerseMessageCard(message: 'Loading today’s verse...');
        }

        final verse = snapshot.data!;

        return ClipRRect(
          borderRadius: BorderRadius.circular(22),
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.asset(
                  _backgroundAsset,
                  fit: BoxFit.cover,
                  errorBuilder: (_, error, stackTrace) {
                    return Container(color: AppColors.darkText);
                  },
                ),
              ),
              Positioned.fill(
                child: Container(color: Colors.black.withValues(alpha: 0.40)),
              ),
              Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Daily Verse',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      verse.text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${verse.reference} (${verse.translation})',
                      style: const TextStyle(
                        color: AppColors.accentYellow,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 10,
                      alignment: WrapAlignment.spaceBetween,
                      children: [
                        _VerseAction(
                          icon: Icons.copy_outlined,
                          label: 'Copy',
                          onTap: () async {
                            await Clipboard.setData(
                              ClipboardData(text: verse.shareText),
                            );

                            if (!context.mounted) return;

                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Verse copied.')),
                            );
                          },
                        ),
                        Builder(
                          builder: (shareContext) => _VerseAction(
                            icon: Icons.ios_share_outlined,
                            label: 'Share',
                            onTap: () async {
                              final box =
                                  shareContext.findRenderObject() as RenderBox?;

                              try {
                                await SharePlus.instance.share(
                                  ShareParams(
                                    text: verse.shareText,
                                    sharePositionOrigin: box == null
                                        ? null
                                        : box.localToGlobal(Offset.zero) &
                                              box.size,
                                  ),
                                );
                              } catch (_) {
                                if (!shareContext.mounted) return;

                                ScaffoldMessenger.of(shareContext).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Could not share the verse. Try Copy instead.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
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
        );
      },
    );
  }

  void _showVerseReader(BuildContext context, BibleVerse verse) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF5F9FC),
      constraints: const BoxConstraints(maxWidth: 640),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      clipBehavior: Clip.antiAlias,
      builder: (sheetContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.65,
          minChildSize: 0.35,
          maxChildSize: 0.95,
          builder: (context, scrollController) {
            return SafeArea(
              top: false,
              child: ListView(
                controller: scrollController,
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: const Color(0xFFDFF1F8),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.menu_book_outlined,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Text(
                          'Daily Verse',
                          style: TextStyle(
                            color: AppColors.darkText,
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.4,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close reading panel',
                        onPressed: () => Navigator.of(sheetContext).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    verse.reference,
                    style: const TextStyle(
                      color: AppColors.darkText,
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.6,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFDFF1F8),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'New Living Translation · ${verse.translation}',
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: const Color(0xFFE4EDF2)),
                    ),
                    child: SelectableText(
                      verse.text,
                      style: const TextStyle(
                        color: AppColors.darkText,
                        fontSize: 20,
                        height: 1.75,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  OutlinedButton.icon(
                    onPressed: () async {
                      await Clipboard.setData(
                        ClipboardData(text: verse.shareText),
                      );

                      if (!sheetContext.mounted) return;

                      ScaffoldMessenger.of(sheetContext).showSnackBar(
                        const SnackBar(content: Text('Verse copied.')),
                      );
                    },
                    icon: const Icon(Icons.copy_outlined, size: 18),
                    label: const Text('Copy verse'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryBlue,
                      minimumSize: const Size.fromHeight(50),
                      side: const BorderSide(color: Color(0xFFCCE3EE)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                  ),
                  const SizedBox(height: 22),
                  Text(
                    verse.attribution,
                    style: const TextStyle(
                      color: AppColors.mutedText,
                      fontSize: 11,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            );
          },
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
