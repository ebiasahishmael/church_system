class ChurchAnnouncement {
  const ChurchAnnouncement({
    required this.title,
    required this.date,
    required this.time,
    required this.location,
    required this.branch,
    required this.imagePath,
    required this.message,
  });

  final String title;
  final String date;
  final String time;
  final String location;
  final String branch;
  final String imagePath;
  final String message;
}
