import 'dart:async';
import 'package:flutter/material.dart';
import '../../features/teachings/data/sermons_service.dart';
import 'sermon_card.dart';

class TeachingCarousel extends StatefulWidget {
  const TeachingCarousel({super.key});
  @override
  State<TeachingCarousel> createState() => _TeachingCarouselState();
}

class _TeachingCarouselState extends State<TeachingCarousel> {
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    _load();
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (ModalRoute.of(context)?.isCurrent == true) _load();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    if (_busy) return;
    _busy = true;
    try {
      final data = await SermonsService.load(
        limit: 4,
      ).timeout(const Duration(seconds: 15));
      if (mounted) {
        setState(() {
          _rows = List<Map<String, dynamic>>.from(data['rows'] as List);
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      _busy = false;
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SizedBox(
        height: 184,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_rows.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: Text(
          _failed
              ? 'Teachings could not be loaded. Please try again later.'
              : 'No sermons published yet.',
        ),
      );
    }
    return SizedBox(
      height: 184,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _rows.length,
        separatorBuilder: (_, index) => const SizedBox(width: 14),
        itemBuilder: (context, index) =>
            SizedBox(width: 260, child: SermonCard(sermon: _rows[index])),
      ),
    );
  }
}
