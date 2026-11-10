import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../shared/models/bible_verse.dart';

class DailyVerseService {
  static String? _cachedDate;
  static BibleVerse? _cachedVerse;

  Future<BibleVerse> fetchTodayVerse() async {
    final today = DateTime.now().toUtc().toIso8601String().split('T').first;

    if (_cachedDate == today && _cachedVerse != null) {
      return _cachedVerse!;
    }

    final response = await Supabase.instance.client.functions.invoke(
      'daily-verse',
    );

    final data = Map<String, dynamic>.from(response.data as Map);

    if (response.status != 200 || data['html'] is! String) {
      throw StateError('Could not load today’s NLT verse.');
    }

    final document = html_parser.parse(data['html'] as String);
    final verses = document.querySelectorAll('verse_export');

    if (verses.isEmpty) {
      throw StateError('The Bible service returned an unexpected response.');
    }

    final passages = <String>[];

    for (final verse in verses) {
      // Exclude verse numbers, headings and translator footnotes.
      final cleaned = verse.clone(true);

      for (final element in cleaned.querySelectorAll(
        '.vn, .tn, .a-tn, .fn, .a-fn, '
        '.chapter-number, .subhead, .bk_ch_vs_header',
      )) {
        element.remove();
      }

      // Preserve spacing between paragraphs and poetry lines.
      for (final paragraph in cleaned.querySelectorAll('p')) {
        paragraph.append(dom.Text(' '));
      }

      final text = cleaned.text.replaceAll(RegExp(r'\s+'), ' ').trim();

      if (text.isNotEmpty) {
        passages.add(text);
      }
    }

    if (passages.isEmpty) {
      throw StateError('No verse text was returned.');
    }

    final verse = BibleVerse(
      reference: data['reference'] as String,
      text: passages.join(' '),
      translation: 'NLT',
    );

    _cachedDate = data['date'] as String;
    _cachedVerse = verse;

    return verse;
  }
}
