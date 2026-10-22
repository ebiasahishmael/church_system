import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../shared/models/bible_verse.dart';

class DailyVerseService {
  static const _references = [
    'Matthew 11:28',
    'Psalm 23:1',
    'Isaiah 41:10',
    'Jeremiah 29:11',
    'Philippians 4:13',
    'Romans 8:28',
    'Psalm 46:1',
    'Proverbs 3:5-6',
    'John 3:16',
    'Joshua 1:9',
    'Psalm 121:1-2',
    'Lamentations 3:22-23',
  ];

  Future<BibleVerse> fetchTodayVerse() async {
    final today = DateTime.now();
    final startDate = DateTime(2026, 1, 1);
    final dayNumber = today.difference(startDate).inDays.abs();

    final reference = _references[dayNumber % _references.length];

    final url = Uri.https('bible-api.com', '/$reference', {
      'translation': 'web',
    });

    final response = await http.get(url).timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception('Could not load today’s verse.');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;

    return BibleVerse(
      reference: data['reference'] as String,
      text: (data['text'] as String).trim(),
      translation: 'WEB',
    );
  }
}
