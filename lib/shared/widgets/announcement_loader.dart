import 'package:flutter/material.dart';

import '../../features/communications/data/church_announcements.dart';
import '../models/church_announcement.dart';

class AnnouncementLoader extends StatefulWidget {
  const AnnouncementLoader({
    super.key,
    required this.builder,
    this.limit,
    this.revision = 0,
  });

  final int? limit;
  final int revision;
  final Widget Function(
    BuildContext context,
    List<ChurchAnnouncement> announcements,
  )
  builder;

  @override
  State<AnnouncementLoader> createState() => _AnnouncementLoaderState();
}

class _AnnouncementLoaderState extends State<AnnouncementLoader> {
  late Future<List<ChurchAnnouncement>> _future;

  @override
  void initState() {
    super.initState();
    _future = ChurchAnnouncements.load(limit: widget.limit);
  }

  @override
  void didUpdateWidget(covariant AnnouncementLoader oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.revision != widget.revision ||
        oldWidget.limit != widget.limit) {
      _future = ChurchAnnouncements.load(limit: widget.limit);
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<ChurchAnnouncement>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: TextButton.icon(
              onPressed: () {
                setState(() {
                  _future = ChurchAnnouncements.load(limit: widget.limit);
                });
              },
              icon: const Icon(Icons.refresh),
              label: const Text('Could not load announcements. Retry'),
            ),
          );
        }

        final announcements = snapshot.data ?? [];

        if (announcements.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No announcements published yet.'),
          );
        }

        return widget.builder(context, announcements);
      },
    );
  }
}
