class ChurchAnnouncement {
  const ChurchAnnouncement({
    this.id,
    required this.title,
    required this.date,
    required this.time,
    required this.location,
    required this.branch,
    required this.imagePath,
    required this.message,
  });
  final String? id;
  final String title;
  final String date;
  final String time;
  final String location;
  final String branch;
  final String imagePath;
  final String message;

  factory ChurchAnnouncement.fromMap(Map<String, dynamic> data) {
    final start = DateTime.parse(data['starts_at'] as String).toUtc();

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final hour = start.hour.toString().padLeft(2, '0');
    final minute = start.minute.toString().padLeft(2, '0');

    final branchData = data['branches'];
    final branchName = branchData is Map
        ? branchData['name'] as String? ?? 'Church-wide'
        : 'Church-wide';

    return ChurchAnnouncement(
      id: data['id'] as String,
      title: data['title'] as String,
      date: '${start.day} ${months[start.month - 1]} ${start.year}',
      time: '$hour:$minute GMT',
      location: data['location'] as String,
      branch: branchName,
      imagePath: data['image_path'] as String,
      message: data['message'] as String,
    );
  }
}
